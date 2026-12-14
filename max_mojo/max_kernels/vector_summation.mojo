# Summation kernel


from std.bit import log2_floor
from std.sys import has_accelerator

from max.gpu.host import DeviceContext
from max.gpu import thread_idx
from max.gpu.sync import barrier
from max.gpu.memory import AddressSpace
from layout import TileTensor, row_major, stack_allocation


# Kernel

def sum_vector[SIZE: Int, BLOCK_SIZE: Int](
    values: TileTensor[DType.float32, type_of(row_major[SIZE]()), ImmutAnyOrigin],
    output: TileTensor[DType.float32, type_of(row_major[1]()), MutAnyOrigin]
):
    var tid = thread_idx.x

    # Element sums by thread
    var local_sum = Float32(0)
    var i = tid
    while i < SIZE:
        local_sum += values[i]
        i += BLOCK_SIZE

    # Store thread sums in shared memory.
    var shared = stack_allocation[
        DType.float32,
        address_space=AddressSpace.SHARED,
    ](row_major[BLOCK_SIZE]())

    shared[tid] = local_sum
    barrier()

    # Reduce the shared values. BLOCK_SIZE must be a power of two.
    comptime for step in range(log2_floor(BLOCK_SIZE)):
        # Move towards 0 with the >> operation
        comptime offset = BLOCK_SIZE >> (step + 1)
        if tid < offset:
            shared[tid] += shared[tid + offset]
        barrier()

    # Thread zero writes the total.
    if tid == 0:
        output[0] = shared[0]


# Main

def main() raises:
    comptime if not has_accelerator():
        print("No compatible GPU found")
        return

    comptime SIZE = 48
    comptime BLOCK_SIZE = 16
    comptime INPUT_LAYOUT = row_major[SIZE]()
    comptime OUTPUT_LAYOUT = row_major[1]()

    comptime if not_power_of_2[BLOCK_SIZE]():
        print("Error: BLOCK_SIZE must be a power of 2")
        return

    var ctx = DeviceContext()

    # Create and fill the input on the CPU.
    var input_host = ctx.enqueue_create_host_buffer[DType.float32](SIZE)
    ctx.synchronize()

    var result = Float32(0)
    for i in range(SIZE):
        input_host[i] = Float32(i + 1)
        result += input_host[i]

    # Allocate GPU buffers. The outut buffer is of size == 1
    var input_device = ctx.enqueue_create_buffer[DType.float32](SIZE)
    var output_device = ctx.enqueue_create_buffer[DType.float32](1)
    ctx.enqueue_copy(dst_buf=input_device, src_buf=input_host)

    var input = TileTensor(input_device, INPUT_LAYOUT)
    var output = TileTensor(output_device, OUTPUT_LAYOUT)

    # Run the kernel operation in one shot
    ctx.enqueue_function[sum_vector[SIZE, BLOCK_SIZE]](
        input,
        output,
        grid_dim=1,
        block_dim=BLOCK_SIZE,
    )

    # Get the answer
    var result_host = ctx.enqueue_create_host_buffer[DType.float32](1)
    ctx.enqueue_copy(dst_buf=result_host, src_buf=output_device)
    ctx.synchronize()

    print("Sum:", result_host[0])
    comptime ftol = 1e-06
    debug_assert(abs(result_host[0] - result) <= ftol,
        ("Precision error", result_host[0] ,result))


# Utility functions

def is_power_of_2[N: Int32]() -> Bool:
    return (N > 0) & (N & (N-1) == 0)

def not_power_of_2[N: Int32]() -> Bool:
    return not is_power_of_2[N]()

