#include <opencv2/opencv.hpp>
#include <cuda_runtime.h>
#include <iostream>

#define DIM 512

__global__ void ripple_kernel(unsigned char* ptr, int ticks) {
    int x = threadIdx.x + blockIdx.x * blockDim.x;
    int y = threadIdx.y + blockIdx.y * blockDim.y;

    if (x < DIM && y < DIM) {
        float fx = x - DIM / 2.0f;
        float fy = y - DIM / 2.0f;
        float d = sqrtf(fx * fx + fy * fy);

        unsigned char grey = (unsigned char)(128.0f + 127.0f *
                             cosf(d / 10.0f - ticks / 7.0f) / (d / 10.0f + 1.0f));
        ptr[y * DIM + x] = grey;
    }
}

int main() {
    cv::Mat host_img(DIM, DIM, CV_8UC1);

    unsigned char* dev_ptr = nullptr;
    if (cudaMalloc(&dev_ptr, DIM * DIM * sizeof(unsigned char)) != cudaSuccess) {
        std::cerr << "cudaMalloc failed: " << cudaGetErrorString(cudaGetLastError()) << std::endl;
        return -1;
    }

    dim3 block(16, 16);
    dim3 grid((DIM + block.x - 1) / block.x, (DIM + block.y - 1) / block.y);

    const int fps = 30;
    const int total_frames = 300;  // 10 秒动画
    cv::Size frame_size(DIM, DIM);
    int fourcc = cv::VideoWriter::fourcc('m', 'p', '4', 'v');
    cv::VideoWriter writer("ripple_animation.mp4", fourcc, fps, frame_size, false);

    if (!writer.isOpened()) {
        std::cerr << "Error: Could not open the video writer. "
                  << "Check if FFmpeg backend is available." << std::endl;
        cudaFree(dev_ptr);
        return -1;
    }

    for (int ticks = 0; ticks < total_frames; ++ticks) {
        ripple_kernel<<<grid, block>>>(dev_ptr, ticks);

        cudaError_t err = cudaGetLastError();
        if (err != cudaSuccess) {
            std::cerr << "Kernel launch failed: " << cudaGetErrorString(err) << std::endl;
            break;
        }
        err = cudaDeviceSynchronize();
        if (err != cudaSuccess) {
            std::cerr << "Kernel execution failed: " << cudaGetErrorString(err) << std::endl;
            break;
        }

        err = cudaMemcpy(host_img.data, dev_ptr, DIM * DIM * sizeof(unsigned char), cudaMemcpyDeviceToHost);
        if (err != cudaSuccess) {
            std::cerr << "cudaMemcpy failed: " << cudaGetErrorString(err) << std::endl;
            break;
        }

        writer.write(host_img);
    }

    writer.release();
    cudaFree(dev_ptr);

    std::cout << "Animation saved to ripple_animation.mp4 ("
              << total_frames << " frames @ " << fps << " fps)" << std::endl;
    return 0;
}
