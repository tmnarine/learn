# Parallel but inefficient way of estimating pi using random numbers


from std.bit import log2_floor
from std.sys import has_accelerator
from std.random.philox import Random

from max.gpu.host import DeviceContext
from max.gpu import thread_idx
from max.gpu.sync import barrier
from max.gpu.memory import AddressSpace
from layout import TileTensor, row_major, stack_allocation


# Kernel

def monte_carlo_pi_vector[SIZE: Int, BLOCK_SIZE: Int](
    inside: TileTensor[DType.int32, type_of(row_major[1]()), MutAnyOrigin]
):
    var tid = thread_idx.x
    var generator = Random(seed=UInt64(42), subsequence=UInt64(tid))

    # Random x and y values to evaluate inside check
    var local_sum = Int32(0)
    var i = tid
    while i < SIZE:
        var values = generator.step_uniform()
        var x = values[0]
        var y = values[1]
        var zz = x*x + y*y
        var is_inside = zz <= 1.0
        if is_inside:
            local_sum += 1
        i += BLOCK_SIZE

    # Store thread sums in shared memory.
    var shared = stack_allocation[
        DType.int32,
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
        inside[0] = shared[0]


# Main

def main() raises:
    comptime if not has_accelerator():
        print("No compatible GPU found")
        return

    comptime SIZE = 32768 * 1000
    comptime BLOCK_SIZE = 256
    comptime OUTPUT_LAYOUT = row_major[1]()

    comptime if not_power_of_2[BLOCK_SIZE]():
        print("Error: BLOCK_SIZE must be a power of 2")
        return

    var ctx = DeviceContext()

    # Sync.
    ctx.synchronize()

    # Allocate GPU buffers. The outut buffer is of size == 1
    var inside_device = ctx.enqueue_create_buffer[DType.int32](1)

    var inside = TileTensor(inside_device, OUTPUT_LAYOUT)

    # Run the kernel operation in one shot
    ctx.enqueue_function[monte_carlo_pi_vector[SIZE, BLOCK_SIZE]](
        inside,
        grid_dim=1,
        block_dim=BLOCK_SIZE,
    )

    # Get the answer
    var inside_host = ctx.enqueue_create_host_buffer[DType.int32](1)
    ctx.enqueue_copy(dst_buf=inside_host, src_buf=inside_device)
    ctx.synchronize()

    print("Inside:", inside_host[0], "Total:", SIZE)
    var pi = Float32(4 * inside_host[0]) / SIZE
    print("Pi", pi)


# Utility functions

def is_power_of_2[N: Int32]() -> Bool:
    return (N > 0) & (N & (N-1) == 0)

def not_power_of_2[N: Int32]() -> Bool:
    return not is_power_of_2[N]()

