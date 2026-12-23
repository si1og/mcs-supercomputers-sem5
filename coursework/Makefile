MPICXX ?= mpicxx
CXXFLAGS ?= -O3 -std=c++17 -Wall -Wextra -Wpedantic
sources := src/main.cpp src/dataset.cpp src/similarity.cpp
headers := src/dataset.hpp src/similarity.hpp

.PHONY: all
all: build/similarity

build/similarity: $(sources) $(headers)
	mkdir -p build
	$(MPICXX) $(CXXFLAGS) -fopenmp $(sources) $(LDFLAGS) -o $@
