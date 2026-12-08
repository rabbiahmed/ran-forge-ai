
#include <cuda_runtime.h>

#include <cstddef>
#include <cstdlib>
#include <iostream>
#include <vector>

namespace {

constexpr std::size_t kElementCount = 1'048'576;
constexpr int kThreadsPerBlock = 256;

#define CUDA_CHECK(call)                                      \
    do {                                                      \
        cudaError_t error = (call);                           \
        if (error != cudaSuccess) {                           \
            std::cerr << "CUDA error: "                       \
                      << cudaGetErrorString(error)            \
                      << " at " << __FILE__ << ":"            \
                      << __LINE__ << '\n';                    \
            std::exit(EXIT_FAILURE);                          \
        }                                                     \
    } while (false)

__global__ void vectorAdd(
    const float* a,
    const float* b,
    float* result,
    std::size_t count)
{
    const std::size_t index =
        blockIdx.x * blockDim.x + threadIdx.x;

    if (index < count) {
        result[index] = a[index] + b[index];
    }
}

} // namespace

int main()
{
    const std::size_t bytes =
        kElementCount * sizeof(float);

    std::vector<float> hostA(kElementCount, 1.5F);
    std::vector<float> hostB(kElementCount, 2.5F);
    std::vector<float> hostResult(kElementCount, 0.0F);

    float* deviceA = nullptr;
    float* deviceB = nullptr;
    float* deviceResult = nullptr;

    CUDA_CHECK(cudaMalloc(&deviceA, bytes));
    CUDA_CHECK(cudaMalloc(&deviceB, bytes));
    CUDA_CHECK(cudaMalloc(&deviceResult, bytes));

    CUDA_CHECK(cudaMemcpy(
        deviceA,
        hostA.data(),
        bytes,
        cudaMemcpyHostToDevice
    ));

    CUDA_CHECK(cudaMemcpy(
        deviceB,
        hostB.data(),
        bytes,
        cudaMemcpyHostToDevice
    ));

    const int blocks =
        static_cast<int>(
            (kElementCount + kThreadsPerBlock - 1)
            / kThreadsPerBlock
        );

    vectorAdd<<<blocks, kThreadsPerBlock>>>(
        deviceA,
        deviceB,
        deviceResult,
        kElementCount
    );

    CUDA_CHECK(cudaGetLastError());
    CUDA_CHECK(cudaDeviceSynchronize());

    CUDA_CHECK(cudaMemcpy(
        hostResult.data(),
        deviceResult,
        bytes,
        cudaMemcpyDeviceToHost
    ));

    bool passed = true;

    for (std::size_t i = 0; i < kElementCount; ++i) {
        if (hostResult[i] != 4.0F) {
            std::cerr << "Validation failed at index "
                      << i << '\n';
            passed = false;
            break;
        }
    }

    CUDA_CHECK(cudaFree(deviceA));
    CUDA_CHECK(cudaFree(deviceB));
    CUDA_CHECK(cudaFree(deviceResult));

    if (!passed) {
        return EXIT_FAILURE;
    }

    std::cout << "RANForge CUDA vector addition PASSED\n";
    std::cout << "Elements: " << kElementCount << '\n';
    std::cout << "Threads per block: "
              << kThreadsPerBlock << '\n';
    std::cout << "Blocks: " << blocks << '\n';

    return EXIT_SUCCESS;
}