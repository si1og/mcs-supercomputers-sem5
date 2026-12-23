#include "dataset.hpp"
#include "similarity.hpp"

#include <algorithm>
#include <array>
#include <chrono>
#include <fstream>
#include <iomanip>
#include <iostream>
#include <stdexcept>
#include <string_view>

#include <mpi.h>

namespace {

using Clock = std::chrono::steady_clock;

enum class Mode {
  Sequential,
  OpenMp,
  Mpi,
  Hybrid
};

Mode parseMode(std::string_view flag) {
  if (flag == "--seq") {
    return Mode::Sequential;
  }
  if (flag == "--omp") {
    return Mode::OpenMp;
  }
  if (flag == "--mpi") {
    return Mode::Mpi;
  }
  if (flag == "--hybrid") {
    return Mode::Hybrid;
  }
  throw std::runtime_error("Unknown execution mode");
}

double secondsSince(Clock::time_point start) {
  return std::chrono::duration<double>(Clock::now() - start).count();
}

void reference(const Matrix& matrix, const char* path, bool save) {
  if (save) {
    std::ofstream output(path, std::ios::binary);
    output.write(reinterpret_cast<const char*>(matrix.data()), matrix.size() * sizeof(matrix.front()));
    if (!output) {
      throw std::runtime_error("Cannot save the reference");
    }
    return;
  }
  std::ifstream input(path, std::ios::binary);
  std::array<std::uint64_t, 8192> block{};
  for (std::size_t start = 0; start < matrix.size(); start += block.size()) {
    const auto count = std::min(block.size(), matrix.size() - start);
    if (!input.read(reinterpret_cast<char*>(block.data()), count * sizeof(block.front())) ||
        !std::equal(block.begin(), block.begin() + count, matrix.begin() + start)) {
      throw std::runtime_error("The result differs from the sequential reference");
    }
  }
  if (input.peek() != std::char_traits<char>::eof()) {
    throw std::runtime_error("Wrong reference length");
  }
}

} // namespace

int main(int argc, char** argv) {
  int rank = 0;
  int ranks = 1;
  bool mpiInitialized = false;
  try {
    if (argc != 3 && !(argc == 5 && (std::string_view(argv[3]) == "save" || std::string_view(argv[3]) == "check"))) {
      throw std::runtime_error("Usage: similarity --seq|--omp|--mpi|--hybrid INPUT.csv [save|check REFERENCE.bin]");
    }
    const auto mode = parseMode(argv[1]);
    if (mode == Mode::Mpi || mode == Mode::Hybrid) {
      int provided = 0;
      if (MPI_Init_thread(&argc, &argv, MPI_THREAD_FUNNELED, &provided) != MPI_SUCCESS) {
        throw std::runtime_error("Cannot initialize MPI");
      }
      mpiInitialized = true;
      if (provided < MPI_THREAD_FUNNELED) {
        throw std::runtime_error("MPI_THREAD_FUNNELED unavailable");
      }
      MPI_Comm_rank(MPI_COMM_WORLD, &rank);
      MPI_Comm_size(MPI_COMM_WORLD, &ranks);
    }

    const auto start = Clock::now();
    CsvDatasetLoader loader;
    Dataset dataset;
    if (rank == 0) {
      dataset = loader.load(argv[2]);
    }
    const double prepare = secondsSince(start);
    SimilarityProcessor processor;
    Calculation result;
    switch (mode) {
      case Mode::Sequential:
        result = processor.sequential(dataset);
        break;
      case Mode::OpenMp:
        result = processor.openMp(dataset);
        break;
      case Mode::Mpi:
        result = processor.mpi(dataset, rank, ranks);
        break;
      case Mode::Hybrid:
        result = processor.hybrid(dataset, rank, ranks);
        break;
    }

    if (rank == 0) {
      const auto stage = Clock::now();
      const auto top = processor.topGames(result.matrix, dataset.games);
      const double resultTime = secondsSince(stage);
      const double total = secondsSince(start);
      if (argc == 5) {
        reference(result.matrix, argv[4], std::string_view(argv[3]) == "save");
      }
      if (argc == 3 || std::string_view(argv[3]) == "save") {
        for (const auto& [score, game] : top) {
          std::cerr << "8930," << game << ',' << std::setprecision(12) << score << '\n';
        }
      }
      std::cout << std::fixed << std::setprecision(6) << ranks << ',' << result.threads << ','
                << prepare << ',' << result.distributeTime << ',' << result.computeTime << ','
                << result.reduceTime << ',' << resultTime << ',' << total << '\n';
    }
    if (mpiInitialized) {
      MPI_Finalize();
    }
  } catch (const std::exception& error) {
    std::cerr << "Rank " << rank << ": " << error.what() << '\n';
    if (mpiInitialized) {
      MPI_Abort(MPI_COMM_WORLD, 1);
    }
    return 1;
  }
  return 0;
}
