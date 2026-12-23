#pragma once

#include <cstddef>
#include <cstdint>
#include <vector>

struct Users {
  std::vector<int> ends;
  std::vector<std::uint64_t> entries;

  int offset(std::size_t user) const {
    return user == 0 ? 0 : ends[user - 1];
  }
};

struct Dataset {
  std::vector<std::uint32_t> games;
  Users users;
};

inline std::size_t triangle(std::size_t size) {
  return size * (size + 1) / 2;
}

class CsvDatasetLoader {
public:
  Dataset load(const char* path) const;
};
