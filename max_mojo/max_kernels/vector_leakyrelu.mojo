# Leakyrelu kernel

from std.sys import has_accelerator
from std.time import perf_counter_ns

from max.gpu.host import DeviceContext
from max.gpu import block_dim, block_idx, thread_idx
from layout import TileTensor, row_major


# Kernel

def leakyrelu_vector[SIZE: Int, ALPHA: Float32](
    values: TileTensor[DType.float32, type_of(row_major[SIZE]()), ImmutAnyOrigin],
    output: TileTensor[DType.float32, type_of(row_major[SIZE]()), MutAnyOrigin]
):
    var tid = thread_idx.x
    var bid = block_idx.x
    var index = bid * block_dim.x + tid

    if index < SIZE:
        var value = values[index]
        output[index] = value if (value > 0) else ALPHA * value


# Main

def main() raises:
    comptime if not has_accelerator():
        print("# No gpu found");
        return

    comptime SIZE = 128
    comptime BLOCK_SIZE = 16
    comptime INPUT_LAYOUT = row_major[SIZE]()
    comptime OUTPUT_LAYOUT = row_major[SIZE]()

    # Hyperparameter
    comptime ALPHA: Float32 = 0.01

    var ctx = DeviceContext()
    print("Found GPU:", ctx.name())

    var input_host_buffer = ctx.enqueue_create_host_buffer[DType.float32](SIZE);
    ctx.synchronize()

    for i in range(SIZE):
        if i % 2 == 0:
            input_host_buffer[i] = Float32(i+1)
        else:
            input_host_buffer[i] = -Float32(i+1)

    var input_device_buffer = ctx.enqueue_create_buffer[DType.float32](SIZE)
    var output_device_buffer = ctx.enqueue_create_buffer[DType.float32](SIZE)
    ctx.enqueue_copy(dst_buf=input_device_buffer, src_buf=input_host_buffer)

    var input = TileTensor(input_device_buffer, INPUT_LAYOUT)
    var output = TileTensor(output_device_buffer, OUTPUT_LAYOUT)

    var gd: Int32 = (SIZE + BLOCK_SIZE - 1) // BLOCK_SIZE
    print("# Grids ", gd)

    # Start timer
    var start_time_ns = perf_counter_ns()

    ctx.enqueue_function[leakyrelu_vector[SIZE, ALPHA]](
        input,
        output,
        grid_dim=gd,
        block_dim=BLOCK_SIZE
    )

    var result_host_buffer = ctx.enqueue_create_host_buffer[DType.float32](SIZE)
    ctx.enqueue_copy(dst_buf=result_host_buffer, src_buf=output_device_buffer)
    ctx.synchronize()
    
    # Stop timer
    var elapsed_time_ns = perf_counter_ns() - start_time_ns
    print("# Leaky RELU: \n", input_host_buffer, "\n", result_host_buffer)
    print("# Time (ns)", elapsed_time_ns)

    # Check results
    comptime ftol = 1e-06
    for i in range(SIZE):
        var value = input_host_buffer[i] if input_host_buffer[i] > 0 else ALPHA * input_host_buffer[i]
        debug_assert(abs(value-result_host_buffer[i]) <= ftol, ("Precision error", i))

