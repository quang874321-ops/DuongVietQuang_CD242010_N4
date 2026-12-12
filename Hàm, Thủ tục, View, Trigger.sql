USE QuanLyQuanLau;
GO
CREATE OR ALTER FUNCTION fn_TinhTongThanhToan (
    @DoanhThuGop DECIMAL(18, 2),
    @TienGiamGia DECIMAL(18, 2),
    @PhuThu DECIMAL(18, 2),
    @ThueVAT DECIMAL(4, 2)
)
RETURNS DECIMAL(18, 2)
AS
BEGIN
    DECLARE @SauGiam DECIMAL(18, 2);
    SET @SauGiam = @DoanhThuGop - ISNULL(@TienGiamGia, 0) + ISNULL(@PhuThu, 0);
    IF @SauGiam < 0 SET @SauGiam = 0;
    RETURN ROUND(@SauGiam * (1 + ISNULL(@ThueVAT, 0.08)), 0);
END;
GO

-- -------------------------------------------------------------------------
-- 2. VIEW: Báo cáo tổng hợp Giờ làm việc (GLV) & Lương thưởng theo nhân viên
-- -------------------------------------------------------------------------
CREATE OR ALTER VIEW vw_TongHopCongNhanVien
AS
SELECT 
    nv.MaNV,
    nv.HoTen,
    nv.BoPhan,
    nv.LoaiHopDong,
    COUNT(pc.MaCa) AS TongSoCa,
    SUM(pc.SoGioQuyDoiGLV * clv.HeSoLuong) AS TongGioQuyDoi_GLV,
    SUM(clv.PhuCapCa) AS TongPhuCap,
    SUM(pc.ThuongKPI) AS TongThuongKPI,
    SUM(pc.TienPhat) AS TongTienPhat
FROM NHAN_VIEN nv
LEFT JOIN PHAN_CONG_CHAM_CONG pc ON nv.MaNV = pc.MaNV AND pc.TrangThai IN (N'Đã duyệt', N'Đã chốt')
LEFT JOIN CA_LAM_VIEC clv ON pc.MaCa = clv.MaCa
GROUP BY nv.MaNV, nv.HoTen, nv.BoPhan, nv.LoaiHopDong;
GO

-- -------------------------------------------------------------------------
-- 3. VIEW: Báo cáo cảnh báo nguyên liệu dưới mức tồn kho tối thiểu
-- -------------------------------------------------------------------------
CREATE OR ALTER VIEW vw_CanhBaoTonKho
AS
SELECT 
    MaNL,
    TenNguyenLieu,
    DonViTinh,
    TonKhoHienTai,
    TonToiThieu,
    (TonToiThieu - TonKhoHienTai) AS LuongCanNhapThem
FROM NGUYEN_LIEU
WHERE TonKhoHienTai <= TonToiThieu;
GO

-- -------------------------------------------------------------------------
-- 4. THỦ TỤC LƯU TRỮ (STORED PROCEDURE): Quản lý duyệt hủy món bằng mã PIN
-- -------------------------------------------------------------------------
CREATE OR ALTER PROCEDURE sp_DuyetHuyMonBangPIN
    @MaHD VARCHAR(20),
    @MaMon VARCHAR(15),
    @MaNV_QuanLy VARCHAR(15),
    @MaPIN VARCHAR(10),
    @LyDoHuy NVARCHAR(255),
    @TruKho BIT -- 1: Trừ kho (món đã chế biến hỏng), 0: Hoàn kho (chưa chế biến)
AS
BEGIN
    SET NOCOUNT ON;
    BEGIN TRY
        BEGIN TRANSACTION;

        -- Kiểm tra quyền Quản lý và mã PIN
        IF NOT EXISTS (
            SELECT 1 FROM NHAN_VIEN 
            WHERE MaNV = @MaNV_QuanLy AND VaiTro = N'Quản lý' AND MaPIN = @MaPIN
        )
        BEGIN
            RAISERROR(N'Mã PIN không chính xác hoặc nhân viên không có quyền Quản lý!', 16, 1);
            ROLLBACK TRANSACTION;
            RETURN;
        END

        -- Cập nhật trạng thái món thành Đã hủy
        UPDATE CHI_TIET_HOA_DON
        SET TrangThaiCheBien = N'Đã hủy',
            LyDoHuy = @LyDoHuy,
            NguoiDuyetHuy = @MaNV_QuanLy
        WHERE MaHD = @MaHD AND MaMon = @MaMon;

        -- Nếu món đã chế biến lỗi (@TruKho = 1) -> Khấu trừ nguyên liệu theo BOM
        IF @TruKho = 1
        BEGIN
            UPDATE nl
            SET nl.TonKhoHienTai = nl.TonKhoHienTai - (ct.SoLuong * bom.SoLuongTieuHao)
            FROM NGUYEN_LIEU nl
            INNER JOIN DINH_MUC_BOM bom ON nl.MaNL = bom.MaNL
            INNER JOIN CHI_TIET_HOA_DON ct ON bom.MaMon = ct.MaMon
            WHERE ct.MaHD = @MaHD AND ct.MaMon = @MaMon;
        END

        -- Tính lại DoanhThuGop và TongThanhToan cho Hóa đơn (loại trừ món đã hủy)
        DECLARE @NewDTGop DECIMAL(18, 2);
        SELECT @NewDTGop = ISNULL(SUM(SoLuong * DonGia), 0)
        FROM CHI_TIET_HOA_DON
        WHERE MaHD = @MaHD AND TrangThaiCheBien <> N'Đã hủy';

        UPDATE HOA_DON
        SET DoanhThuGop = @NewDTGop,
            TongThanhToan = dbo.fn_TinhTongThanhToan(@NewDTGop, TienGiamGia, PhuThu, ThueVAT)
        WHERE MaHD = @MaHD;

        -- Ghi nhật ký hệ thống (Audit Log)
        INSERT INTO NHAT_KY_HE_THONG (HanhDong, DoiTuongTacDong, LyDo, MaNV)
        VALUES (N'Duyệt hủy món bằng mã PIN', @MaHD + ' - ' + @MaMon, @LyDoHuy, @MaNV_QuanLy);

        COMMIT TRANSACTION;
        PRINT N'Hủy món thành công và đã cập nhật lại hóa đơn!';
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW;
    END CATCH
END;
GO

-- -------------------------------------------------------------------------
-- 5. TRIGGER 1: Tự động trừ kho theo định mức BOM & trả bàn Trống khi thanh toán
-- -------------------------------------------------------------------------
CREATE OR ALTER TRIGGER trg_ThanhToanHoaDon_TruKhoBOM
ON HOA_DON
AFTER UPDATE
AS
BEGIN
    SET NOCOUNT ON;

    -- Chỉ kích hoạt khi trạng thái chuyển sang 'Đã thanh toán'
    IF UPDATE(TrangThai)
    BEGIN
        -- 1. Trừ tồn kho nguyên liệu dựa trên các món hợp lệ (không bị hủy)
        UPDATE nl
        SET nl.TonKhoHienTai = nl.TonKhoHienTai - (ct.SoLuong * bom.SoLuongTieuHao)
        FROM NGUYEN_LIEU nl
        INNER JOIN DINH_MUC_BOM bom ON nl.MaNL = bom.MaNL
        INNER JOIN CHI_TIET_HOA_DON ct ON bom.MaMon = ct.MaMon
        INNER JOIN inserted i ON ct.MaHD = i.MaHD
        INNER JOIN deleted d ON i.MaHD = d.MaHD
        WHERE i.TrangThai = N'Đã thanh toán' 
          AND d.TrangThai <> N'Đã thanh toán'
          AND ct.TrangThaiCheBien <> N'Đã hủy';

        -- 2. Chuyển trạng thái Bàn về 'Trống'
        UPDATE b
        SET b.TrangThai = N'Trống'
        FROM BAN b
        INNER JOIN inserted i ON b.MaBan = i.MaBan
        WHERE i.TrangThai = N'Đã thanh toán';
    END
END;
GO

-- -------------------------------------------------------------------------
-- 6. TRIGGER 2: Ngăn chặn sửa đổi bảng chấm công sau khi đã Chốt công (QT07)
-- -------------------------------------------------------------------------
CREATE OR ALTER TRIGGER trg_KhoaChinhSuaBangCongDaChot
ON PHAN_CONG_CHAM_CONG
INSTEAD OF UPDATE
AS
BEGIN
    SET NOCOUNT ON;

    -- Nếu bản ghi cũ đã ở trạng thái 'Đã chốt', yêu cầu phải ghi log hoặc chặn sửa trực tiếp
    IF EXISTS (SELECT 1 FROM deleted WHERE TrangThai = N'Đã chốt')
    BEGIN
        RAISERROR(N'Vi phạm QT07: Bảng chấm công kỳ này đã khóa sổ (Đã chốt), không thể tự ý chỉnh sửa!', 16, 1);
        RETURN;
    END

    -- Cho phép cập nhật bình thường nếu chưa chốt
    UPDATE pc
    SET pc.GioVaoThucTe = i.GioVaoThucTe,
        pc.GioRaThucTe = i.GioRaThucTe,
        pc.SoGioQuyDoiGLV = i.SoGioQuyDoiGLV,
        pc.ThuongKPI = i.ThuongKPI,
        pc.TienPhat = i.TienPhat,
        pc.MinhChungURL = i.MinhChungURL,
        pc.TrangThai = i.TrangThai,
        pc.NguoiDuyet = i.NguoiDuyet
    FROM PHAN_CONG_CHAM_CONG pc
    INNER JOIN inserted i ON pc.MaNV = i.MaNV AND pc.MaCa = i.MaCa AND pc.NgayLamViec = i.NgayLamViec;
END;
GO
