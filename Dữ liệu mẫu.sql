USE QuanLyQuanLau;
GO

-- 1. Khu vực & Bàn
INSERT INTO KHU_VUC VALUES 
('KV01', N'Tầng 1 - Sảnh chính', 0),
('KV02', N'Tầng 2 - Không gian mở', 0),
('KV03', N'Phòng VIP', 200000);

INSERT INTO BAN VALUES 
('B01', N'Bàn 01', 4, N'Đang phục vụ', 'KV01'),
('B02', N'Bàn 02', 4, N'Trống', 'KV01'),
('B03', N'Bàn 03', 6, N'Đã đặt trước', 'KV02'),
('VIP01', N'Phòng VIP 01', 10, N'Trống', 'KV03');

-- 2. Đặt bàn
INSERT INTO DAT_BAN VALUES 
('DB2026001', N'Trần Minh Tuấn', '0912345678', 6, '2026-12-12 19:00:00', N'Chờ nhận bàn', 'B03');

-- 3. Nhân viên (Gồm các thành viên Nhóm 2 làm nhân sự vận hành)
INSERT INTO NHAN_VIEN VALUES 
('NV01', N'Dương Việt Quang', N'Quản lý', N'Điều hành', N'Chính thức', 'quangdv', '123456', '9999'),
('NV02', N'Vũ Danh Sơn', N'Thu ngân', N'Thu ngân', N'Chính thức', 'sonvd', '123456', '1111'),
('NV03', N'Cao Văn Nghĩa', N'Phục vụ', N'Sảnh', N'Part-time', 'nghiacv', '123456', NULL),
('NV04', N'Nguyễn Công Huy', N'Bếp', N'Bếp', N'Chính thức', 'huync', '123456', NULL),
('NV05', N'Lê Thị Mai', N'Thủ kho', N'Kho', N'Chính thức', 'mailt', '123456', NULL);

-- 4. Ca làm việc
INSERT INTO CA_LAM_VIEC VALUES 
('CA_SANG', N'Ca Sáng (8h)', '08:00:00', '16:00:00', 1.0, 0),
('CA_TOI', N'Ca Tối (8h)', '15:00:00', '23:00:00', 1.0, 30000),
('CA_GAY', N'Ca Gãy Trưa - Tối', '10:00:00', '21:00:00', 1.0, 50000),
('CA_OT', N'Ca Tăng Ca (OT)', '22:00:00', '01:00:00', 1.5, 40000);

-- 5. Phân công & Chấm công
INSERT INTO PHAN_CONG_CHAM_CONG VALUES 
('NV03', 'CA_TOI', '2026-12-12', '2026-12-12 15:02:00', '2026-12-12 23:00:00', 8.0, 50000, 0, 'uploads/mc_nghia_1212.jpg', N'Đã duyệt', 'NV01'),
('NV04', 'CA_TOI', '2026-12-12', '2026-12-12 14:55:00', '2026-12-12 23:05:00', 8.0, 50000, 0, NULL, N'Đã duyệt', 'NV01');

-- 6. Danh mục & Món ăn
INSERT INTO DANH_MUC VALUES 
('DM01', N'Nước lẩu'),
('DM02', N'Thịt nhúng'),
('DM03', N'Combo lẩu'),
('DM04', N'Đồ uống');

INSERT INTO MON_AN VALUES 
('M01', N'Nước lẩu Thái Tomyum', N'Nồi', 99000, N'Cả ngày', N'Còn', 'DM01'),
('M02', N'Ba chỉ bò Mỹ (200g)', N'Đĩa', 129000, N'Cả ngày', N'Còn', 'DM02'),
('M03', N'Combo Lẩu Bò 4 người', N'Set', 599000, N'Tối', N'Còn', 'DM03'),
('M04', N'Coca Cola lon', N'Lon', 20000, N'Cả ngày', N'Còn', 'DM04');

-- 7. Nguyên liệu & Định mức BOM
INSERT INTO NGUYEN_LIEU VALUES 
('NL01', N'Cốt lẩu Thái cô đặc', N'Lít', 50.0, 10.0),
('NL02', N'Thịt ba chỉ bò Mỹ', N'Kg', 40.0, 5.0),
('NL03', N'Coca Cola lon 330ml', N'Lon', 240.0, 48.0);

INSERT INTO DINH_MUC_BOM VALUES 
('M01', 'NL01', 1.500), -- 1 nồi lẩu tốn 1.5 lít cốt lẩu
('M02', 'NL02', 0.200), -- 1 đĩa ba chỉ bò tốn 0.2 kg (200g)
('M03', 'NL01', 1.500), -- Combo gồm 1 nồi lẩu
('M03', 'NL02', 0.600), -- Combo gồm 600g thịt bò
('M04', 'NL03', 1.000); -- 1 lon Coca trừ 1 lon

-- 8. Khuyến mãi
INSERT INTO KHUYEN_MAI VALUES 
('KM10', N'Giảm 10% khai trương', N'Phần trăm', 10, '2026-12-01', '2026-12-31'),
('KM50K', N'Voucher giảm 50.000đ', N'Tiền mặt', 50000, '2026-12-01', '2026-12-31');

-- 9. Hóa đơn & Chi tiết hóa đơn mẫu (Đang phục vụ tại Bàn 01)
INSERT INTO HOA_DON VALUES 
('HD2026121201', '2026-12-12 18:30:00', NULL, 748000, 50000, 0, 0.08, 753840, N'Tiền mặt', N'Đang phục vụ', 'B01', 'NV03', 'NV02', 'KM50K');

INSERT INTO CHI_TIET_HOA_DON VALUES 
('HD2026121201', 'M03', 1, 599000, N'Ít cay', N'Hoàn thành', NULL, NULL),
('HD2026121201', 'M02', 1, 129000, NULL, N'Hoàn thành', NULL, NULL),
('HD2026121201', 'M04', 1, 20000, N'Ướp lạnh', N'Hoàn thành', NULL, NULL);

-- 10. Nhật ký hệ thống mẫu
INSERT INTO NHAT_KY_HE_THONG (HanhDong, DoiTuongTacDong, LyDo, MaNV) VALUES 
(N'Duyệt phân công ca', N'NV03 - CA_TOI (12/12/2026)', N'Đủ định mức nhân sự sảnh', 'NV01');
GO
