#include "similarity.hpp"

#include <algorithm>
#include <array>
#include <chrono>
#include <cmath>
#include <numeric>

#include <mpi.h>
#include <omp.h>

namespace {

using Clock = std::chrono::steady_clock;

double secondsSince(Clock::time_point start) {
  return std::chrono::duration<double>(Clock::now() - start).count();
}

struct Contribution {
  int begin;
  int end;
};

struct RowIndex {
  std::vector<std::size_t> offsets;
  std::vector<Contribution> contributions;
};

RowIndex indexRows(const Users& users, std::size_t games) {
  RowIndex index;
  index.offsets.resize(games + 1);
  for (const auto entry : users.entries) {
    ++index.offsets[(entry >> 32) + 1];
  }
  std::partial_sum(index.offsets.begin(), index.offsets.end(), index.offsets.begin());

  index.contributions.resize(users.entries.size());
  auto next = index.offsets;
  for (std::size_t user = 0; user < users.ends.size(); ++user) {
    const int begin = users.offset(user);
    for (int end = begin; end < users.ends[user]; ++end) {
      const auto game = users.entries[end] >> 32;
      index.contributions[next[game]++] = {begin, end + 1};
    }
  }
  return index;
}

void accumulateRow(const Users& users, const RowIndex& index, std::size_t game, Matrix& matrix) {
  auto* row = matrix.data() + triangle(game);
  for (std::size_t j = index.offsets[game]; j < index.offsets[game + 1]; ++j) {
    const auto [begin, end] = index.contributions[j];
    const std::uint64_t time = static_cast<std::uint32_t>(users.entries[end - 1]);
    for (int i = begin; i < end; ++i) {
      const auto entry = users.entries[i];
      row[entry >> 32] += time * static_cast<std::uint32_t>(entry);
    }
  }
}

Matrix computeSequential(const Users& users, std::size_t games) {
  const auto index = indexRows(users, games);
  Matrix matrix(triangle(games));
  for (std::size_t game = 0; game < games; ++game) {
    accumulateRow(users, index, game, matrix);
  }
  return matrix;
}

Matrix computeOpenMp(const Users& users, std::size_t games, int& threadCount) {
  const auto index = indexRows(users, games);
  Matrix matrix(triangle(games));
#pragma omp parallel
  {
#pragma omp single nowait
    threadCount = omp_get_num_threads();
#pragma omp for schedule(dynamic, 8)
    for (std::size_t game = 0; game < games; ++game) {
      accumulateRow(users, index, game, matrix);
    }
  }
  return matrix;
}

Users distribute(const Users& users, int rank, int ranks) {
  // For each rank, send its user offsets and its packed entries separately.
  std::vector<int> userCounts(ranks), userOffsets(ranks);
  std::vector<int> entryCounts(ranks), entryOffsets(ranks);
  std::vector<int> dimensions(3 * ranks);
  if (rank == 0) {
    std::vector<std::uint64_t> work(1, 0);
    for (std::size_t i = 0; i < users.ends.size(); ++i) {
      work.push_back(work.back() + triangle(users.ends[i] - users.offset(i)));
    }
    int start = 0;
    for (int r = 0; r < ranks; ++r) {
      const auto part = static_cast<std::uint64_t>(r + 1);
      const auto target = work.back() / ranks * part + (work.back() % ranks * part) / ranks;
      const int end = r + 1 == ranks ? static_cast<int>(users.ends.size())
                                     : static_cast<int>(std::lower_bound(work.begin(), work.end(), target) - work.begin());
      userOffsets[r] = start;
      userCounts[r] = end - start;
      entryOffsets[r] = users.offset(start);
      entryCounts[r] = users.offset(end) - entryOffsets[r];
      dimensions[3 * r] = userCounts[r];
      dimensions[3 * r + 1] = entryCounts[r];
      dimensions[3 * r + 2] = entryOffsets[r];
      start = end;
    }
  }
  std::array<int, 3> shape{};
  MPI_Scatter(dimensions.data(), 3, MPI_INT, shape.data(), 3, MPI_INT, 0, MPI_COMM_WORLD);
  Users local;
  local.ends.resize(shape[0]);
  local.entries.resize(shape[1]);
  MPI_Scatterv(users.ends.data(), userCounts.data(), userOffsets.data(), MPI_INT,
               local.ends.data(), shape[0], MPI_INT, 0, MPI_COMM_WORLD);
  MPI_Scatterv(users.entries.data(), entryCounts.data(), entryOffsets.data(), MPI_UINT64_T,
               local.entries.data(), shape[1], MPI_UINT64_T, 0, MPI_COMM_WORLD);
  for (int& end : local.ends) {
    end -= shape[2];
  }
  return local;
}

} // namespace

Calculation SimilarityProcessor::sequential(const Dataset& dataset) const {
  Calculation result;
  const auto stage = Clock::now();
  result.matrix = computeSequential(dataset.users, dataset.games.size());
  result.computeTime = secondsSince(stage);
  return result;
}

Calculation SimilarityProcessor::openMp(const Dataset& dataset) const {
  Calculation result;
  const auto stage = Clock::now();
  result.matrix = computeOpenMp(dataset.users, dataset.games.size(), result.threads);
  result.computeTime = secondsSince(stage);
  return result;
}

Calculation SimilarityProcessor::mpi(Dataset& dataset, int rank, int ranks) const {
  return distributed(dataset, rank, ranks, false);
}

Calculation SimilarityProcessor::hybrid(Dataset& dataset, int rank, int ranks) const {
  return distributed(dataset, rank, ranks, true);
}

Calculation SimilarityProcessor::distributed(Dataset& dataset, int rank, int ranks, bool threaded) const {
  Calculation result;
  auto stage = Clock::now();
  auto games = static_cast<int>(dataset.games.size());
  MPI_Bcast(&games, 1, MPI_INT, 0, MPI_COMM_WORLD);
  const auto elements = static_cast<int>(triangle(games));
  auto users = distribute(dataset.users, rank, ranks);
  dataset.users = {};
  MPI_Barrier(MPI_COMM_WORLD);
  result.distributeTime = secondsSince(stage);

  stage = Clock::now();
  if (threaded) {
    result.matrix = computeOpenMp(users, games, result.threads);
  } else {
    result.matrix = computeSequential(users, games);
  }
  MPI_Barrier(MPI_COMM_WORLD);
  result.computeTime = secondsSince(stage);

  stage = Clock::now();
  if (rank == 0) {
    MPI_Reduce(MPI_IN_PLACE, result.matrix.data(), elements, MPI_UINT64_T, MPI_SUM, 0, MPI_COMM_WORLD);
  } else {
    MPI_Reduce(result.matrix.data(), nullptr, elements, MPI_UINT64_T, MPI_SUM, 0, MPI_COMM_WORLD);
  }
  result.reduceTime = secondsSince(stage);
  return result;
}

std::vector<std::pair<double, std::uint32_t>> SimilarityProcessor::topGames(const Matrix& matrix,
                                                            const std::vector<std::uint32_t>& games) const {
  std::vector<std::pair<double, std::uint32_t>> related;
  const auto found = std::lower_bound(games.begin(), games.end(), 8930);
  if (found == games.end() || *found != 8930) {
    return related;
  }
  const auto query = static_cast<std::size_t>(found - games.begin());
  const auto queryNorm = matrix[triangle(query) + query];
  if (queryNorm == 0) {
    return related;
  }
  for (std::size_t game = 0; game < games.size(); ++game) {
    const auto norm = matrix[triangle(game) + game];
    if (game != query && norm != 0) {
      const auto dot = matrix[triangle(std::max(query, game)) + std::min(query, game)];
      const auto score = dot / std::sqrt(static_cast<double>(queryNorm) * static_cast<double>(norm));
      related.emplace_back(score, games[game]);
    }
  }
  auto order = [](const auto& a, const auto& b) {
    return a.first == b.first ? a.second < b.second : a.first > b.first;
  };
  const auto count = std::min<std::size_t>(10, related.size());
  std::partial_sort(related.begin(), related.begin() + count, related.end(), order);
  related.resize(count);
  return related;
}
