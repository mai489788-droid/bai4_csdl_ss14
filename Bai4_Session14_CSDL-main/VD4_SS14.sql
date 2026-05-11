USE RikkeiClinicDB_SS14;

-- Phần A : Phân tích & Đề xuất đa giải pháp

-- Định nghĩa I/O
/*  - Đầu vào: p_patient_id => mã bệnh nhân
			   p_amount => số tiền thanh toán
- Đầu ra: message => thông báo trạng thái
Loại tham số: IN => nhận dữ liệu đầu vào
			  OUT => trả thông báo trạng thái
*/

-- Đề xuất 2 giải pháp
/* - Giả pháp 1: chạy cập nhật trực tiếp và bắt lỗi hệ thống
+ Ý tưởng : UPDATE trực tiếp , dùng rollback khi lỗi
+ Ví dụ lỗi: Mất kết nối, sai khóa ngoại, lỗi transaction
+ Ưu điểm: Code ngắn, dễ viết
+ Nhược điểm: Không kiểm tra logic nghiệp vụ trước, có thể bị âm ví, không chặn số tiền âm, chiến lược 2: Kiểm tra dữ liệu trước rồi mới cập nhật

- Giải pháp 2 : Kiểm tra dữ liệu trước rồi mới cập nhật
+ Ý tưởng: lấy số dư ví hiện tại, kiểm tra:tiền thanh toán > 0,số dư đủ thanh toán
+ Nếu sai: rollback, trả thông báo lỗi
+ Nếu hợp lệ: trừ ví, giảm công nợ, commit
+ Ưu điểm: An toàn dữ liệu, không âm ví, kiểm soát nghiệp vụ tốt, tránh mất tiền oan
+ Nhược điểm: Code dài hơn, nhiều bước xử lý hơn
*/

-- So sánh và Lựa chọn
/*  Tiêu chí	      Chiến lược 1	    Chiến lược 2
	Kiểm tra số dư	   Không	          Có
    Chặn số âm	       Không	          Có
	An toàn dữ liệu	   Trung bình	      Cao
    Dễ code	            Dễ	              Khó hơn
    Độ tin cậy	        Thấp hơn	       Cao
    
- Lựa chọn : Chọn Chiến lược 2 vì đảm bảo tính toàn vẹn dữ liệu và an toàn giao dịch.
*/
-- Phần B : Thiết kế & Triển khai
-- Thiết kế luồng
/* Bắt đầu transaction: 
- Lấy số dư ví hiện tại
- Kiểm tra số tiền có hợp lệ không
- Kiểm tra ví có đủ tiền không
- Nếu lỗi: rollback, trả thông báo
- Nếu hợp lệ: trừ tiền ví, giảm công nợ, commit, trả thành công
*/
-- Triển khai Code

DROP PROCEDURE IF EXISTS PayHospitalFee;

DELIMITER //

CREATE PROCEDURE PayHospitalFee(
    IN p_patient_id INT,
    IN p_amount DECIMAL(18,2),
    OUT message VARCHAR(255)
)

BEGIN

    DECLARE v_balance DECIMAL(18,2);

    START TRANSACTION;

    SELECT balance
    INTO v_balance
    FROM Wallets
    WHERE patient_id = p_patient_id;

    IF p_amount <= 0 THEN
        ROLLBACK;
			SET message = 'Lỗi: Số tiền thanh toán không hợp lệ';
    ELSEIF v_balance < p_amount THEN
        ROLLBACK;
			SET message = 'Lỗi: Số dư ví không đủ';
    ELSE
        UPDATE Wallets
        SET balance = balance - p_amount
        WHERE patient_id = p_patient_id;

        UPDATE Patient_Invoices
        SET total_due = total_due - p_amount
        WHERE patient_id = p_patient_id;

        COMMIT;

			SET message = 'Thanh toán thành công';

    END IF;

END //

DELIMITER ;

-- Nghiệm thu
--  (1) Giao dịch hợp lệ
CALL PayHospitalFee(1, 100000, @message);

-- (2) Chặn lỗi khi số dư ví không đủ
CALL PayHospitalFee(2, 200000, @message);

-- 3) Bẫy lỗi dữ liệu khi truyền vào số tiền thanh toán là số âm (VD: -50000).
CALL PayHospitalFee(1, -50000, @message);