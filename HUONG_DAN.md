# Mô phỏng Vivado và nạp Arty A7-35T

## Bản demo thực hiện gì?

Máy tính gửi 512 mẫu số có dấu, mỗi mẫu 8 bit, qua cổng USB-UART trên kit.
FPGA tính giá trị trung bình của khung, trừ trung bình, tính tự tương quan
ở các độ trễ ứng với dải 200–2.000 Hz, chọn đỉnh rồi trả về chu kỳ và tần
số qua UART.

Tần số lấy mẫu **16.000 mẫu/giây** là thông tin của dãy mẫu do máy tính tạo.
Tốc độ UART là **115.200 baud**. Hai con số này có vai trò khác nhau: bản
demo xử lý một khung dữ liệu đã lấy mẫu, chưa đo trực tiếp sóng analog
theo thời gian thực.

## 1. Mô phỏng trong Vivado

Mở PowerShell tại thư mục này và chạy:

    vivado -mode batch -source scripts/simulate.tcl

Nếu lệnh vivado chưa có trong PATH, mở Vivado rồi nhập vào Tcl Console:

    source D:/dot2ki1nam4/ttcs2/baocao/scripts/create_project.tcl
    launch_simulation
    run all

Testbench tự gửi 5 khung. Kết quả mong đợi:

    PASS: status=0 lag=16 frequency=1000 Hz
    PASS: status=0 lag=64 frequency=250 Hz
    PASS: status=0 lag=8 frequency=2000 Hz
    PASS: status=0 lag=80 frequency=200 Hz
    PASS: status=1 lag=0 frequency=0 Hz
    ALL TESTS PASSED

Trong cửa sổ sóng, theo dõi uart_rx_i, rx_data, sample_count, state, lag,
acc, r0, best_lag, found, tx_data và uart_tx_o. Khi cần giải thích báo cáo,
giá trị lag=16 tại fs=16.000 Hz cho T=1 ms và f=1.000 Hz.

## 2. Tạo bitstream

Chạy:

    vivado -mode batch -source scripts/build_bitstream.tcl

Script tạo project cho chip xc7a35ticsg324-1L, tổng hợp, triển khai và
tạo bitstream. Kiểm tra hai báo cáo trong thư mục build:
utilization.txt và timing_summary.txt. Bitstream ở thư mục run impl_1
của project build/vivado_arty35. Trong Vivado GUI có thể mở project rồi chọn
Generate Bitstream.

## 3. Nạp và chạy trên kit

Sau khi sửa đường timing, một project kiểm chứng riêng đã chạy XSim với
5/5 ca thử đạt, implementation đạt WNS +3,876 ns ở clock 100 MHz và tạo
bitstream tại output/arty_a7_35_autocorr_verified.bit. Project Vivado
đang mở có thể vẫn hiển thị kết quả timing âm của lượt chạy trước khi
sửa RTL. Để cập nhật project đó, chạy lại Run Synthesis, Run Implementation
và Generate Bitstream; chấp nhận Reset Runs nếu Vivado hỏi. Bạn cũng có
thể nạp trực tiếp bitstream đã kiểm chứng trong thư mục output.

1. Dùng cáp USB nối cổng USB-JTAG/UART của Arty A7-35T với máy tính.
2. Trong Vivado chọn Open Hardware Manager, Open Target, Auto Connect,
   Program Device; chọn bitstream vừa tạo hoặc
   output/arty_a7_35_autocorr_verified.bit.
3. Xem Device Manager để tìm COM port của USB-UART.
4. Trên máy tính cài Python 3 và pyserial:

       python -m pip install pyserial

5. Gửi thử sóng sin 1 kHz; thay COM5 bằng cổng thật:

       python tools/send_frame.py COM5 --frequency 1000

   Kỳ vọng kit trả lag=16, chu kỳ=1,000 ms và tần số=1.000 Hz. Tiếp theo
   thử --frequency 250, kỳ vọng lag=64.

LED0 sáng khi nhận khung, LED1 khi tính, LED2 khi tìm thấy đỉnh, LED3
khi phát kết quả. Nút BTN0 đặt lại bộ xử lý nếu truyền bị ngắt giữa chừng.
Sau khi gửi đủ khung, hãy đợi 6 byte phản hồi rồi mới gửi khung mới.

## Cách giải thích trong báo cáo

Với fs=16.000 Hz và dải đo 200–2.000 Hz, chu kỳ cần tìm là 8–80 mẫu.
FPGA tính:

    R[k] = SUM n=0..430 OF (x[n]-mean)*(x[n+k]-mean)

Độ trễ k=0 là mốc năng lượng. FPGA chọn đỉnh cục bộ đầu tiên ở k=8..80
với biên độ ít nhất bằng một nửa R[0], sau đó xuất f=fs/k. Trường hợp
tín hiệu hằng có R[0]=0 nên trả về trạng thái không phát hiện chu kỳ.

Giao thức: máy tính gửi A5 5A rồi đúng 512 byte mẫu ở dạng bù hai. FPGA
trả về 5A A5, status, lag, byte cao tần số, byte thấp tần số. Các byte
không phải ký tự văn bản.

Giới hạn cần nêu: khoảng cách lag chỉ có độ phân giải 1 mẫu; nhiễu và
nhiều họa âm có thể làm chọn sai đỉnh; dải 200–2.000 Hz là cấu hình của
ví dụ này. Nếu cần đo tín hiệu analog thật, phải bổ sung ADC/XADC và
đồng bộ tốc độ lấy mẫu thật.

Chân clock, UART, nút và LED lấy từ XDC chính thức của Digilent cho
Arty A7-35 Rev. D/E:
https://github.com/Digilent/digilent-xdc/blob/master/Arty-A7-35-Master.xdc
