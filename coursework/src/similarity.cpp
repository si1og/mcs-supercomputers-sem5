#include "similarity.hpp"

#include <algorithm>
#include <array>
#include <chrono>
#include <cmath>

#include <mpi.h>
#include <omp.h>

namespace {

using Clock = std::chrono::steady_clock;

double secondsSince(Clock::time_point start) {
  return std::chrono::duration<double>(Clock::now() - start).count();
}

void accumulateUser(const Users& users, std::size_t user, Matrix& matrix) {
  const int begin = users.offset(user);
  const int end = users.ends[user];
  for (int j = begin; j < end; ++j) {
    const auto entry = users.entries[j];
    const auto row = triangle(entry >> 32);
    const auto time = static_cast<std::uint32_t>(entry);
    for (int i = begin; i <= j; ++i) {
      const auto other = users.entries[i];
      matrix[row + (other >> 32)] += std::uint64_t{time} * static_cast<std::uint32_t>(other);
    }
  }
}

Matrix computeSequential(const Users& users, std::size_t elements) {
  Matrix matrix(elements);
  for (std::size_t user = 0; user < users.ends.size(); ++user) {
    accumulateUser(users, user, matrix);
  }
  return matrix;
}

Matrix computeOpenMp(const Users& users, std::size_t elements, int& threadCount) {
  std::vector<Matrix> matrices(omp_get_max_threads());
#pragma omp parallel
  {
#pragma omp single nowait
    threadCount = omp_get_num_threads();
    auto& local = matrices[omp_get_thread_num()];
    local.resize(elements);
#pragma omp for schedule(dynamic, 32)
    for (std::size_t user = 0; user < users.ends.size(); ++user) {
      accumulateUser(users, user, local);
    }
  }
  auto matrix = std::move(matrices.front());
  if (threadCount > 1) {
#pragma omp parallel for schedule(static)
    for (std::size_t i = 0; i < elements; ++i) {
      for (int thread = 1; thread < threadCount; ++thread) {
        matrix[i] += matrices[thread][i];
      }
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
  result.matrix = computeSequential(dataset.users, triangle(dataset.games.size()));
  result.computeTime = secondsSince(stage);
  return result;
}

Calculation SimilarityProcessor::openMp(const Dataset& dataset) const {
  Calculation result;
  const auto stage = Clock::now();
  result.matrix = computeOpenMp(dataset.users, triangle(dataset.games.size()), result.threads);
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
  auto elements = static_cast<int>(triangle(dataset.games.size()));
  MPI_Bcast(&elements, 1, MPI_INT, 0, MPI_COMM_WORLD);
  auto users = distribute(dataset.users, rank, ranks);
  dataset.users = {};
  MPI_Barrier(MPI_COMM_WORLD);
  result.distributeTime = secondsSince(stage);

  stage = Clock::now();
  if (threaded) {
    result.matrix = computeOpenMp(users, elements, result.threads);
  } else {
    result.matrix = computeSequential(users, elements);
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
