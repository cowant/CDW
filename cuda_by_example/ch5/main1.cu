#include <iostream>
#include <vector>
#include <random>
#include <algorithm>

#define N 10000000

__global__ void add(int* a, int* b, int* c) {
    int idx = blockIdx.x * blockDim.x + threadIdx.x;
    while (idx < N) {
        c[idx] = a[idx] + b[idx];
        idx += gridDim.x * blockDim.x;
    }
}

int main() {
    std::random_device rd;
    std::mt19937 gen(rd());

    const std::size_t n = N;
    std::uniform_int_distribution<int> dist(1, 10000);
    std::vector<int> v1(n), v2(n), v3(n);
    std::generate(v1.begin(), v1.end(), [&] { return dist(gen); });
    std::generate(v2.begin(), v2.end(), [&] { return dist(gen); });

    int* dev_v1;
    int* dev_v2;
    int* dev_v3;

    if (cudaError_t err = cudaMalloc(&dev_v1, sizeof(int) * n); err != cudaSuccess) {
        printf("%s:%d:%s: cudaMalloc failed: %s\n", __FILE__, __LINE__, __func__, cudaGetErrorString(err));
    }

    if (cudaError_t err = cudaMalloc(&dev_v2, sizeof(int) * n); err != cudaSuccess) {
        printf("%s:%d:%s: cudaMalloc failed: %s\n", __FILE__, __LINE__, __func__, cudaGetErrorString(err));
    }

    if (cudaError_t err = cudaMalloc(&dev_v3, sizeof(int) * n); err != cudaSuccess) {
        printf("%s:%d:%s: cudaMalloc failed: %s\n", __FILE__, __LINE__, __func__, cudaGetErrorString(err));
    }

    if (cudaError_t err = cudaMemcpy(dev_v1, v1.data(), sizeof(int) * n, cudaMemcpyHostToDevice); err != cudaSuccess) {
        printf("%s:%d:%s: cudaMemcpy failed: %s\n", __FILE__, __LINE__, __func__, cudaGetErrorString(err));
    }

    if (cudaError_t err = cudaMemcpy(dev_v2, v2.data(), sizeof(int) * n, cudaMemcpyHostToDevice); err != cudaSuccess) {
        printf("%s:%d:%s: cudaMemcpy failed: %s\n", __FILE__, __LINE__, __func__, cudaGetErrorString(err));
    }


    dim3 block(256);
    dim3 grid(128);

    add<<<grid, block>>>(dev_v1, dev_v2, dev_v3);

    if (cudaError_t err = cudaMemcpy(v3.data(), dev_v3, sizeof(int) * n, cudaMemcpyDeviceToHost); err != cudaSuccess) {
        printf("%s:%d:%s: cudaMemcpy failed: %s\n", __FILE__, __LINE__, __func__, cudaGetErrorString(err));
    }

    for (int i = 0; i < n; i++) {
        if (v1[i] + v2[i] != v3[i]) {
            std::cout << "error" << std::endl;
        }
    }

    return 0;
}
