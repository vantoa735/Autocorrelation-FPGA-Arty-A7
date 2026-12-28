# Hệ thống đo chu kỳ và tần số bằng thuật toán tự tương quan trên FPGA Arty A7-35T

Đây là phiên bản demo phần cứng cho đề tài xử lý tín hiệu số (DSP) của
sinh viên Phạm Văn Toán. Máy tính gửi một khung dữ liệu mẫu qua cầu nối
USB-UART của kit FPGA. FPGA thực hiện loại bỏ giá trị trung bình của
khung mẫu, tính tự tương quan tại các độ trễ cần khảo sát, tìm đỉnh cục
bộ phù hợp, sau đó gửi chu kỳ và tần số đo được trở lại máy tính qua
UART.

## 1. Thông số và phạm vi hoạt động

-   Số lượng mẫu trong mỗi khung: **512 mẫu**.
-   Định dạng mẫu: số nguyên có dấu 8 bit, phạm vi từ -128 đến 127.
-   Tần số lấy mẫu quy ước của dãy dữ liệu: **16.000 mẫu/giây (16
    kHz)**.
-   Dải tần số cần đo: **200 Hz đến 2.000 Hz**.
-   Dải độ trễ tìm kiếm: từ **8 đến 80 mẫu**.
-   Giao tiếp UART: **115.200 baud, 8 bit dữ liệu, không parity, 1 bit
    dừng (8N1)**.
-   Xung nhịp hệ thống FPGA: **100 MHz**.
-   Kit sử dụng: **Digilent Arty A7-35T**, FPGA Artix-7
    `xc7a35ticsg324-1L`.

**Lưu ý về tần số lấy mẫu:** 16 kHz là tần số lấy mẫu được quy ước cho
dãy dữ liệu mà các byte biểu diễn. Các byte không được truyền qua UART
với tốc độ 16.000 mẫu/giây. UART chỉ là phương tiện chuyển một khung gồm
512 mẫu từ máy tính xuống FPGA. Nếu phát triển hệ thống để đo trực tiếp
tín hiệu analog, cần thay nguồn dữ liệu UART bằng nguồn mẫu ADC có bộ
điều khiển lấy mẫu theo thời gian và sử dụng đúng tần số lấy mẫu thực tế
trong phép tính tần số.

## 2. Nguyên lý tính tự tương quan

Sau khi nhận đủ 512 mẫu, FPGA tính giá trị trung bình của khung và trừ
giá trị trung bình khỏi từng mẫu để loại bỏ thành phần một chiều (DC
offset). Với độ trễ (k), điểm tự tương quan được tính theo biểu thức:

\[ R\[k\] = `\sum`{=tex}\_{n=0}\^{430}
(x\[n\]-`\bar`{=tex}{x})(x\[n+k\]-`\bar`{=tex}{x}) \]

Trong đó: - (x\[n\]) là mẫu tín hiệu thứ (n). - (`\bar`{=tex}{x}) là giá
trị trung bình của 512 mẫu trong khung. - (k) là độ trễ tính theo số
mẫu. - Mỗi độ trễ sử dụng cùng 431 phép nhân-cộng để bảo đảm việc so
sánh giữa các độ trễ được đồng nhất.

Thiết kế tính thêm hai độ trễ bảo vệ là 7 và 81 để có thể kiểm tra đỉnh
cục bộ tại hai biên tìm kiếm 8 và 80. FPGA chọn đỉnh cục bộ khác 0 đầu
tiên có giá trị lớn hơn hoặc bằng một nửa (R\[0\]). Quy tắc này phù hợp
với các tín hiệu tuần hoàn đơn giản, ít nhiễu. Sóng hài, tỷ số tín hiệu
trên nhiễu thấp hoặc chu kỳ không nguyên theo số mẫu có thể làm kết quả
sai lệch.

Tần số được tính gần đúng theo:

\[ f = `\frac{f_s}{k}`{=tex} \]

với (f_s = 16.000) Hz và (k) là độ trễ được chọn.

## 3. Cấu trúc các tệp trong dự án

-   `rtl/autocorr_top.sv`: khối điều khiển chính, nhận khung dữ liệu,
    lưu mẫu, tính tự tương quan và tìm đỉnh.
-   `rtl/uart_rx.sv`, `rtl/uart_tx.sv`: các khối thu và phát UART theo
    định dạng 8N1.
-   `tb/tb_autocorr_top.sv`: testbench tự kiểm tra các trường hợp 1 kHz,
    250 Hz, hai biên dải tần và tín hiệu hằng.
-   `constraints/arty_a7_35.xdc`: khai báo chân clock, nút nhấn,
    USB-UART và bốn LED cho Arty A7-35 Rev. D/E.
-   `scripts/*.tcl`: các script tạo project Vivado, mô phỏng, kiểm tra
    thiết kế và tạo bitstream.
-   `tools/send_frame.py`: chương trình Python tạo khung mẫu sin, gửi
    qua UART và đọc phản hồi từ FPGA.

## 4. Mô phỏng trên Vivado

Mở PowerShell tại thư mục gốc của repository và chạy:

``` bash
vivado -mode batch -source scripts/simulate.tcl
```

Hoặc mở Vivado, chọn cửa sổ **Tcl Console** và chạy:

``` tcl
source D:/dot2ki1nam4/ttcs2/baocao/scripts/create_project.tcl
launch_simulation
run all
```

Testbench tự động gửi 5 khung dữ liệu. Kết quả mong đợi:

``` text
PASS: status=0 lag=16 frequency=1000 Hz
PASS: status=0 lag=64 frequency=250 Hz
PASS: status=0 lag=8 frequency=2000 Hz
PASS: status=0 lag=80 frequency=200 Hz
PASS: status=1 lag=0 frequency=0 Hz
ALL TESTS PASSED
```

Nếu mô phỏng thất bại, hãy kiểm tra thông báo lỗi đầu tiên (`fatal`) và
quan sát các tín hiệu UART cùng máy trạng thái FSM trong cửa sổ dạng
sóng. Chỉ tiến hành nạp kit sau khi mô phỏng đạt yêu cầu.

## 5. Tổng hợp, tạo bitstream và nạp kit

1.  Kết nối kit Arty A7-35T với máy tính qua cổng USB-JTAG/UART.

2.  Kiểm tra phiên bản kit là Arty A7-35 Rev. D hoặc Rev. E. Tệp XDC đi
    kèm được xây dựng dựa trên tệp Master XDC của Digilent cho các phiên
    bản này.

3.  Tại thư mục gốc dự án, chạy lệnh:

    ``` bash
    vivado -mode batch -source scripts/build_bitstream.tcl
    ```

    Hoặc mở project được tạo bởi `create_project.tcl` trong Vivado và
    chọn **Generate Bitstream**. Kiểm tra kết quả tổng hợp, triển khai
    và báo cáo timing.

4.  Trong Vivado, mở **Hardware Manager → Open Target → Auto Connect →
    Program Device**, sau đó chọn tệp bitstream `autocorr_top.bit` được
    tạo ra.

5.  Mở **Device Manager** của Windows để xác định cổng COM tương ứng với
    USB-UART của kit.

6.  Cài Python 3 và thư viện `pyserial` nếu máy tính chưa có:

    ``` bash
    python -m pip install pyserial
    ```

7.  Gửi thử khung tín hiệu sin 1 kHz (thay `COM5` bằng cổng COM thực
    tế):

    ``` bash
    python tools/send_frame.py COM5 --frequency 1000
    ```

    Kết quả mong đợi: `lag=16`, chu kỳ `1.000 ms`, tần số `1000 Hz`.
    Tiếp tục thử với `--frequency 250`; kết quả mong đợi là `lag=64`.

Chương trình Python sẽ đóng cổng COM sau mỗi lần gửi và nhận xong phản
hồi. Nếu quá trình truyền bị ngắt giữa chừng, nhấn **BTN0** trên kit để
reset khối xử lý FPGA. Chỉ gửi khung tiếp theo sau khi đã nhận đủ 6 byte
phản hồi.

### Ý nghĩa các LED trạng thái

-   **LED0:** FPGA đang nhận mẫu.
-   **LED1:** FPGA đang thực hiện tính toán.
-   **LED2:** đã tìm thấy đỉnh tự tương quan hợp lệ.
-   **LED3:** FPGA đang gửi kết quả phản hồi.

## 6. Giao thức UART

### 6.1. Dữ liệu từ máy tính xuống FPGA

Máy tính gửi:

``` text
A5 5A + 512 byte dữ liệu mẫu
```

Mỗi mẫu là một số nguyên có dấu 8 bit, được biểu diễn theo dạng bù hai.
Sau hai byte mở đầu `A5 5A`, phải gửi chính xác 512 byte dữ liệu thô.
Không gửi chuỗi ký tự, dấu phẩy hoặc dữ liệu dạng văn bản thay cho các
byte mẫu.

### 6.2. Dữ liệu FPGA trả về máy tính

FPGA trả về đúng 6 byte:

``` text
5A A5 status lag frequency_hi frequency_lo
```

Ý nghĩa các trường:

-   `5A A5`: hai byte đầu khung phản hồi.
-   `status = 0`: đã tìm thấy đỉnh hợp lệ.
-   `status = 1`: không tìm thấy chu kỳ hợp lệ.
-   `lag`: độ trễ được chọn, tính theo số mẫu.
-   `frequency_hi`, `frequency_lo`: hai byte tần số 16 bit không dấu,
    theo thứ tự byte cao trước (big-endian), đơn vị Hz.

## 7. Nội dung cần ghi nhận khi đánh giá kết quả

Với tín hiệu tuần hoàn sạch có chu kỳ là số nguyên mẫu, đỉnh tự tương
quan khác 0 đầu tiên thường xuất hiện tại độ trễ tương ứng với chu kỳ cơ
bản. Khi đánh giá hệ thống, nên ghi lại:

-   Tần số lấy mẫu của dữ liệu đầu vào.
-   Độ trễ `lag` mà FPGA lựa chọn.
-   Chu kỳ tính được.
-   Tần số đo được.
-   Sai số tuyệt đối và sai số tương đối.
-   Báo cáo tài nguyên FPGA và báo cáo timing.
-   Kết quả thử với DC offset, tín hiệu hằng, nhiễu và tín hiệu có chu
    kỳ không nguyên theo số mẫu.

Quy tắc tìm đỉnh hiện tại phù hợp với tín hiệu thử đơn giản. Nhiễu mạnh,
nhiều họa âm hoặc chu kỳ không nguyên có thể khiến FPGA chọn đỉnh chưa
chính xác. Đây là những giới hạn cần nêu trong báo cáo và có thể tiếp
tục cải thiện ở các phiên bản sau.

## 8. Tài liệu tham khảo

-   Digilent, *Arty A7-35 Master XDC (Rev. D/E)*:
    https://github.com/Digilent/digilent-xdc/blob/master/Arty-A7-35-Master.xdc
-   AMD/Xilinx, *7 Series DSP48E1 Slice User Guide (UG479)*:
    https://docs.amd.com/v/u/en-US/ug479_7Series_DSP48E1
-   AMD/Xilinx, *Block Memory Generator Product Guide (PG058)*:
    https://docs.amd.com/v/u/en-US/blk_mem_gen
-   Duke University, *ECE 485 Lab 1: Autocorrelation and Pitch
    Tracking*: https://pfister.ee.duke.edu/courses/ece485/lab1.pdf
