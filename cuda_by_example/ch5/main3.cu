#include "cuda_runtime.h"
#include <iostream>
#include <vector>
#include <random>
#include <algorithm>

#define Min(a, b) ((a < b) ? (a) : (b))
#define N 100000
#define ThreadsPerBlock 256
#define Blocks Min(32, (N + ThreadsPerBlock - 1) / ThreadsPerBlock)

__global__ dot(float* a, float* b, float* c) {
    __shared__ float cache[ThreadsPreBlock] = {0.0f};

    size_t tid = blockIdx.x * blockDim.x + threadIdx.x;
    while (tid < N) {
        cache[threadIdx.x] += a[tid] + b[tid];
        tid += gridDim.x * blockDim.x;
    }
    __syncthreads;

    size_t i = ThreadsPerBlock / 2;
    while (i > 0) {
        if (threadIdx.x < i) {
            cache[threadIdx.x] += cache[threadIdx.x + i];
        }
        __syncthreads;
        i /= 2;
    }

    if (threadIdx.x == 0) {
        c[blockIdx.x] = cache[0];
    }
}

int main() {
    std::random_device rd;
    std::mt19937 gen(rd());

    const std::size_t n = N;
    std::uniform_real_distribution<float> dist(0.0f, 100.0f);
    std::vector<float> v1(n);
    std::vector<float> v2(n);
    std::vector<float> v3(Blocks);
    std::generate(v1.begin(), v1.end(), [&] { return dist(gen); });
    std::generate(v2.begin(), v2.end(), [&] { return dist(gen); });

    // 分配GPU内存
    float* dev_a = nullptr;
    float* dev_b = nullptr;
    float* dev_c = nullptr;

    if (cudaError_t err = cudaMalloc(&dev_a, sizeof(float) * N); err != cudaSuccess) {
        printf("cudaMalloc failed: %s:%d:%s: %s", __FILE__, __LINE__, __func__, cudaGetErrorString(err));
        return -1;
    }

    if (cudaError_t err = cudaMalloc(&dev_b, sizeof(float) * N); err != cudaSuccess) {
        printf("cudaMalloc failed: %s:%d:%s: %s", __FILE__, __LINE__, __func__, cudaGetErrorString(err));
        return -1;
    }

    if (cudaError_t err = cudaMemcpy(&dev_c, sizeof(float) * Blocks); err != cudaSuccess) {
        printf("cudaMalloc failed: %s:%d:%s: %s", __FILE__, __LINE__, __func__, cudaGetErrorString(err));
        return -1;
    }

    // 从主机拷贝数据到GPU
    if (cudaError_t err = cudaMemcpy(dev_a, v1.data(), sizeof(float) * N, cudaMemcpyHostToDevice); err != cudaSuccess) {
        printf("cudaMemcpy failed: %s:%d:%s: %s", __FILE__, __LINE__, __func__, cudaGetErrorString(err));
        return -1;
    }

    if (cudaError_t err = cudaMemcpy(dev_b, v2.data(), sizeof(float) * N, cudaMemcpyHostToDevice); err != cudaSuccess) {
        printf("cudaMemcpy failed: %s:%d:%s: %s", __FILE__, __LINE__, __func__, cudaGetErrorString(err));
        return -1;
    }

    dot<<<Blocks, ThreadsPerBlock>>>(dev_a, dev_b, dev_c);

    // 从GPU拷贝数据到Host
    if (cudaError_t err = cudaMemcpy(v3.data(), dev_c, sizeof(float) * Blocks, cudaMemcpyDeviceToHost); err != cudaSuccess) {
        printf("cudaMemcpy failed: %s:%d:%s: %s", __FILE__, __LINE__, __func__, cudaGetErrorString(err));
        return -1;
    }

    float sum = 0.0f;
    for (size_t i = 0; i < Blocks; i++) {
        sum += v3[i];
    }

    float sum2 = 0.0f;
    for (size_t i = 0; i < N; i++) {
        sum2 += v1[i] * v2[i];
    }

    std::cout << "dot: " << sum2 << std::endl;

    return 0;
}
