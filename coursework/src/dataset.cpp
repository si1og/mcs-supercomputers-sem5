#include "dataset.hpp"

#include <algorithm>
#include <array>
#include <charconv>
#include <fstream>
#include <limits>
#include <stdexcept>
#include <string>
#include <unordered_map>

namespace {

struct Row {
  std::uint32_t user;
  std::uint32_t game;
  std::uint32_t time;
};

} // namespace

Dataset CsvDatasetLoader::load(const char* path) const {
  std::ifstream input(path);
  std::string line;
  if (!std::getline(input, line)) {
    throw std::runtime_error("Cannot read input CSV");
  }
  if (!line.empty() && line.back() == '\r') {
    line.pop_back();
  }
  if (line != "user_id,game_id,playtime_2weeks,playtime_forever") {
    throw std::runtime_error("Unexpected CSV header");
  }

  std::vector<Row> rows;
  std::unordered_map<std::uint32_t, std::uint32_t> gameIndices;
  while (std::getline(input, line)) {
    if (!line.empty() && line.back() == '\r') {
      line.pop_back();
    }
    const char* begin = line.data();
    const char* end = begin + line.size();

    std::array<std::uint32_t, 4> fields{};

    for (std::size_t i = 0; i < fields.size(); ++i) {
      auto [next, error] = std::from_chars(begin, end, fields[i]);
      if (error != std::errc{} || (i + 1 == fields.size() ? next != end : next == end || *next != ',')) {
        throw std::runtime_error("Invalid CSV row " + std::to_string(rows.size() + 2));
      }
      begin = i + 1 == fields.size() ? next : next + 1;
    }
    rows.push_back({fields[0], fields[1], fields[3]});
    gameIndices.try_emplace(fields[1], 0);
  }
  if (!input.eof() || rows.empty() || rows.size() > static_cast<std::size_t>(std::numeric_limits<int>::max())) {
    throw std::runtime_error("Cannot process CSV row count");
  }
  if (triangle(gameIndices.size()) > static_cast<std::size_t>(std::numeric_limits<int>::max())) {
    throw std::runtime_error("Matrix exceeds the MPI count limit");
  }

  Dataset dataset;
  for (const auto& game : gameIndices) {
    dataset.games.push_back(game.first);
  }
  std::sort(dataset.games.begin(), dataset.games.end());
  for (std::uint32_t i = 0; i < dataset.games.size(); ++i) {
    gameIndices.at(dataset.games[i]) = i;
  }

  std::sort(rows.begin(), rows.end(), [](const Row& x, const Row& y) {
    return x.user == y.user ? x.game < y.game : x.user < y.user;
  });
  std::vector<std::uint64_t> norms(dataset.games.size());
  for (std::size_t i = 0; i < rows.size();) {
    const auto user = rows[i].user;
    do {
      const auto game = rows[i].game;
      std::uint32_t time = 0;
      do {
        time = std::max(time, rows[i].time);
        ++i;
      } while (i < rows.size() && rows[i].user == user && rows[i].game == game);
      if (time > 0) {
        const auto index = gameIndices.at(game);
        const auto square = std::uint64_t{time} * time;
        // Every off-diagonal entry is bounded by the largest diagonal.
        if (square > std::numeric_limits<std::uint64_t>::max() - norms[index]) {
          throw std::runtime_error("A game norm exceeds uint64_t");
        }
        norms[index] += square;
        dataset.users.entries.push_back((std::uint64_t{index} << 32) | time);
      }
    } while (i < rows.size() && rows[i].user == user);
    dataset.users.ends.push_back(static_cast<int>(dataset.users.entries.size()));
  }
  return dataset;
}
