/*
p_patient_id (in, int): mã bệnh nhân thực hiện thanh toán.
p_amount (in, decimal(18,2)): số tiền cần thanh toán.
p_status_msg (out, varchar(255)): thông báo trạng thái trả về màn hình.

bước 1: kiểm tra số tiền truyền vào, nếu bé hơn hoặc bằng 0 thì báo lỗi tiền không hợp lệ
bước 2: kiểm tra số dư ví hiện tại của bệnh nhân xem có đủ để trừ không. nếu không đủ, báo lỗi thiếu tiền
bước 3: mở transaction để gom nhóm các lệnh thay đổi dữ liệu
bước 4: thực hiện trừ tiền trong bảng wallets
bước 5: thực hiện giảm trừ công nợ trong bảng patient_invoices
bước 6: gọi commit để chốt dữ liệu và trả về thông báo thành công
nếu phát sinh lỗi bất ngờ ở bước 4 hoặc 5, bộ exit handler sẽ kích hoạt rollback để hoàn nguyên
*/
drop procedure if exists processhospitalpayment;

delimiter //

create procedure processhospitalpayment(
    in p_patient_id int,
    in p_amount decimal(18,2),
    out p_status_msg varchar(255)
)
begin
    declare v_balance decimal(18,2);

    declare exit handler for sqlexception
    begin
        rollback;
        set p_status_msg = 'lỗi: hệ thống gặp sự cố, giao dịch đã được hoàn tác';
    end;

    if p_amount <= 0 then
        set p_status_msg = 'lỗi: số tiền thanh toán phải lớn hơn 0';
    else
        select balance into v_balance 
        from wallets 
        where patient_id = p_patient_id;

        if v_balance is null then
            set p_status_msg = 'lỗi: không tìm thấy thông tin ví của bệnh nhân';
        sigelseif v_balance < p_amount then
            set p_status_msg = 'lỗi: số dư ví không đủ để thanh toán';
        else
            start transaction;

            update wallets 
            set balance = balance - p_amount 
            where patient_id = p_patient_id;

            update patient_invoices 
            set total_due = total_due - p_amount 
            where patient_id = p_patient_id;

            commit;
            set p_status_msg = 'thanh toán thành công';
        end if;
    end if;
end //

delimiter ;

set @msg1 = '';
call processhospitalpayment(1, 200000.00, @msg1);
select @msg1;

set @msg2 = '';
call processhospitalpayment(1, 900000.00, @msg2);
select @msg2;

set @msg3 = '';
call processhospitalpayment(1, -50000.00, @msg3);
select @msg3;