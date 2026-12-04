# Google search: spigotpi algorithm in python
# Run:  uv run mojo -D ASSERT=all spigotpi.mojo

from std.math import pi


def main():
    comptime N: Int = 1024
    print("# Calculate spigotpi")
    print("# N: ",N, "\n")
    # Result
    var result: List[Int32] = calculate_spigotpi(n=N)
    debug_assert(len(result) > 0, "# Error: no answer generated")
    print_array("# RESULT   ", result)
    # Get expected pi value as an Int32 list
    var numbers: List[Int32] = get_pi_value_as_list(n=N, use_stdlib=False)
    print_array("# EXPECTED ", numbers)
    # Check
    var matches: Bool = True
    for i in range(len(numbers)):
        if i < len(result):
            if numbers[i] != result[i]:
                matches = False
                break
    print("# Result matches = ", "PASS" if matches else "FAIL")


def calculate_spigotpi(n: Int) -> List[Int32]:
    var length: Int32 = Int32((10 * n) // 3) + 1
    var A: List[Int32] = [2 for _ in range(length)]
    var pi_digits: List[Int32] = []

    var nines: Int32 = 0
    var predigit: Int32 = 0

    for _ in range(1, n+1):
        var q: Int32 = 0
        for i in range(length, 0, -1):
            var x: Int32 = 10 * A[i-1] + q * i
            A[i-1] = x % (2 * i -1)
            q = x // (2 * i - 1)

        A[0] = q % 10
        q = q // 10

        if Int32(9) == q:
            nines += 1
        elif Int32(10) == q:
            pi_digits.append(predigit+1)
            for _ in range(nines):
                pi_digits.append(0)
            predigit = 0
            nines = 0
        else:
            pi_digits.append(predigit)
            predigit = q
            if Int32(0) != nines:
                for _ in range(nines):
                    pi_digits.append(9)
                nines =0

    pi_digits.append(predigit)

    return pi_digits^ # xfer data to caller


def get_pi_value_as_list(n: Int, use_stdlib: Bool = False) -> List[Int32]:
    var str: String
    if use_stdlib:
        str = String(pi) # From stdlib
    else:
        str = (
            "031415926535897932384626433832795028841971693993751058209749445923"
            "078164062862089986280348253421170679821480865132823066470938446095"
            "505822317253594081284811174502841027019385211055596446229489549303"
            "819644288109756659334461284756482337867831652712019091456485669234"
            "603486104543266482133936072602491412737245870066063155881748815209"
            "209628292540917153643678925903600113305305488204665213841469519415"
            "116094330572703657595919530921861173819326117931051185480744623799"
            "627495673518857527248912279381830119491298336733624406566430860213"
            "949463952247371907021798609437027705392171762931767523846748184676"
            "694051320005681271452635608277857713427577896091736371787214684409"
            "012249534301465495853710507922796892589235420199561121290219608640"
            "344181598136297747713099605187072113499999983729780499510597317328"
            "160963185950244594553469083026425223082533446850352619311881710100"
            "031378387528865875332083814206171776691473035982534904287554687311"
            "595628638823537875937519577818577805321712268066130019278766111959"
            "09216420198938095257201065485863278"
        )

    var counter: Int = 0
    var numbers: List[Int32] = []
    for char in str:
        if char.is_ascii_digit():
            try:
                numbers.append(Int32(Int(char)))
            except e:
                print("Validation failed:", e)
            else:
                pass
        counter += 1
        # There is an extra 0 at the beginning
        if counter == (n+1):
            break

    return numbers^ # xfer data to caller


def print_array(msg: String, array: List[Int32]):
    print(msg, end="")
    for elem in array:
        print(elem, end="")
    print("\n")

