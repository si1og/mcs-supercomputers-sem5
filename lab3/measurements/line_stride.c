#include "benchmark.h"

enum {
  LINE_TEST_BYTES = 384 * KIB,
  LINE_TEST_BLOCK_BYTES = 512,
  LINE_TEST_MAX_STRIDE = 256,
};

void measure_line_stride(unsigned char* buffer, size_t* order) {
  const size_t blocks = LINE_TEST_BYTES / LINE_TEST_BLOCK_BYTES;
  shuffle(order, blocks);

  for (size_t stride = sizeof(size_t); stride <= LINE_TEST_MAX_STRIDE; stride *= 2) {
    // сдклал два чтения на блок при любом шаге
    for (size_t i = 0; i < blocks; ++i) {
      const size_t first = order[i] * LINE_TEST_BLOCK_BYTES;
      const size_t second = first + stride;
      const size_t next = order[(i + 1) % blocks] * LINE_TEST_BLOCK_BYTES;
      *(size_t*)(buffer + first) = second;
      *(size_t*)(buffer + second) = next;
    }

    measure("line_stride_bytes", stride, buffer, order[0] * LINE_TEST_BLOCK_BYTES, 2 * blocks);
  }
}
