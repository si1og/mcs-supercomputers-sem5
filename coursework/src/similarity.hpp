#pragma once

#include "dataset.hpp"

#include <utility>

using Matrix = std::vector<std::uint64_t>;

struct Calculation {
  Matrix matrix;
  int threads = 1;
  double distributeTime = 0;
  double computeTime = 0;
  double reduceTime = 0;
};

class SimilarityProcessor {
public:
  Calculation sequential(const Dataset& dataset) const;
  Calculation openMp(const Dataset& dataset) const;
  Calculation mpi(Dataset& dataset, int rank, int ranks) const;
  Calculation hybrid(Dataset& dataset, int rank, int ranks) const;

  std::vector<std::pair<double, std::uint32_t>> topGames(
    const Matrix& matrix, const std::vector<std::uint32_t>& games
  ) const;

private:
  Calculation distributed(Dataset& dataset, int rank, int ranks, bool threaded) const;
};
