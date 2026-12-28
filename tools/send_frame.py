"""Send a synthetic sampled signal to Arty A7 and read its measured period."""
import argparse
import math

try:
    import serial
except ImportError as exc:
    raise SystemExit("Install pyserial first: python -m pip install pyserial") from exc

FRAME_SAMPLES = 512
SAMPLE_RATE_HZ = 16000


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("port", help="Windows COM port, for example COM5")
    parser.add_argument("--frequency", type=float, default=1000.0,
                        help="Synthetic sine frequency in Hz (default: 1000)")
    parser.add_argument("--amplitude", type=float, default=60.0)
    parser.add_argument("--offset", type=float, default=10.0)
    args = parser.parse_args()
    if args.frequency != 0.0 and not (200.0 <= args.frequency <= 2000.0):
        parser.error("this FPGA demo searches 200–2000 Hz; use 0 for a constant frame")
    if abs(args.offset) + abs(args.amplitude) > 127:
        parser.error("amplitude and offset must keep samples within signed 8-bit range")

    samples = []
    for n in range(FRAME_SAMPLES):
        value = round(args.offset + args.amplitude * math.sin(
            2 * math.pi * args.frequency * n / SAMPLE_RATE_HZ))
        samples.append(value & 0xFF)

    with serial.Serial(args.port, 115200, timeout=3, write_timeout=3) as link:
        link.reset_input_buffer()
        link.write(bytes([0xA5, 0x5A]) + bytes(samples))
        reply = link.read(6)
    if len(reply) != 6:
        raise SystemExit(f"Only {len(reply)} of 6 response bytes received: {reply.hex(' ')}")
    if reply[:2] != bytes([0x5A, 0xA5]):
        raise SystemExit(f"Unexpected response header: {reply.hex(' ')}")
    status, lag = reply[2], reply[3]
    measured_hz = int.from_bytes(reply[4:6], "big")
    if status:
        print("No reliable periodic peak found in the 200–2000 Hz range.")
    else:
        print(f"Input: {args.frequency:g} Hz (synthetic at fs={SAMPLE_RATE_HZ} Hz)")
        print(f"Measured: lag={lag} samples, period={lag/SAMPLE_RATE_HZ*1000:.3f} ms, "
              f"frequency={measured_hz} Hz")
        print(f"Absolute error: {abs(measured_hz-args.frequency):.3f} Hz")


if __name__ == "__main__":
    main()
