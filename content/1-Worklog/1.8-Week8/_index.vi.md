---
title: "Worklog Tuần 8"
date: 2026-11-30
weight: 8
chapter: false
pre: " <b> 1.8. </b> "
---

### Mục tiêu tuần 8

- Thử cảnh báo bằng lỗi thật và hoàn thiện phần giám sát.
- Làm phần mở rộng bảo mật và vận hành: đăng nhập, phân quyền tài liệu, Guardrails, WAF.
- Kiểm thử trên hệ thống thật, sửa lỗi tìm được và chụp đủ ảnh minh chứng cho bài Workshop.
- Đăng Blog 1 và Blog 2; hoàn thiện Proposal và worklog.

### Công việc trong tuần

| Ngày | Công việc | Kết quả | Tài liệu tham khảo |
|---|---|---|---|
| Thứ 2, 30/11/2026 | - Thử 2 alarm bằng lỗi thật: xóa biến môi trường `KB_ID` của Lambda, sau đó đặt `KB_ID` sai; khôi phục sau khi thử.<br>- Triển khai phần mở rộng bằng script `deploy-security.sh`: Amazon Cognito (đăng nhập, nhóm nhân viên và quản lý, lọc tài liệu theo `access_level`), Amazon DynamoDB (giới hạn số câu hỏi mỗi ngày, lưu 👍/👎), Amazon Bedrock Guardrails (chặn câu tấn công prompt, che số CCCD và số điện thoại), tự Sync khi có tài liệu mới, đọc PDF scan bằng parser Nova Lite, AWS WAF trên CloudFront.<br>- Chụp ảnh console cho các mục 5.4–5.9.<br>- Đăng Blog 1 lên nhóm AWS Study Group. | - Xóa `KB_ID`: Lambda trả 500, cả 2 alarm gửi email; `KB_ID` sai: API trả 502, chỉ alarm `rag-api-5xx` báo; alarm về OK sau khi khôi phục.<br>- Các ca kiểm thử phần mở rộng (18, 20–28) đạt; kiểm thử đơn vị đạt 25/25.<br>- Tắt kiểm tra bám nguồn (contextual grounding) của Guardrails vì chặn nhầm câu trả lời tiếng Việt (chỉ 10/11 câu qua khi bật).<br>- Chi phí vận hành ước tính tăng lên 16,55 USD/tháng, chủ yếu do WAF (7,03 USD) và Guardrails (3,30 USD).<br>- Blog 1 "Bedrock báo lỗi quyền IAM, nhưng thủ phạm thật là quota bằng 0" được duyệt. | [CloudWatch alarm gửi email](https://docs.aws.amazon.com/AmazonCloudWatch/latest/monitoring/AlarmThatSendsEmail.html)<br>[Amazon Cognito user pools](https://docs.aws.amazon.com/cognito/latest/developerguide/cognito-user-pools.html)<br>[Bedrock Guardrails](https://docs.aws.amazon.com/bedrock/latest/userguide/guardrails.html)<br>[AWS WAF](https://docs.aws.amazon.com/waf/latest/developerguide/waf-chapter.html)<br>[Workshop mục 5.9](../../5-workshop/5.9-security/) |
| Thứ 4, 2/12/2026 | - Lên văn phòng.<br>- Thêm 6 tài liệu mẫu bổ sung (Word, Excel, PDF, tài liệu tiếng Anh, tài liệu chỉ dành cho quản lý) và kiểm thử lại toàn bộ câu hỏi.<br>- Vẽ sơ đồ kiến trúc bản mở rộng trong draw.io.<br>- Đặt mật khẩu cho 2 user mẫu, chạy kiểm thử có đăng nhập.<br>- Thử lỗi trên hệ thống thật: Lambda timeout, CORS, cache CloudFront, đường dẫn sai, mở thẳng bucket.<br>- Sửa 2 lỗi tìm được, chụp ảnh còn thiếu cho mục 5.5, 5.8, 5.9.<br>- Cập nhật mục 3.1 cho Blog 1, viết bản nháp Blog 2. | - Một lần Sync nạp đủ 6 tài liệu. Lần kiểm thử đầu đạt 26/28 vì đoạn cần cho ca 17 bị đẩy khỏi 5 đoạn lấy về; tăng lên 7 đoạn và sửa tài liệu tiếng Anh thì đạt 28/28.<br>- Ca 19 (gọi thẳng API Gateway, bỏ qua CloudFront): 401 khi không có token, 403 khi có token, đúng thiết kế. Chạy lại ca 16: 10 × 200, 8 × 429, 12 × 503.<br>- Lỗi 1: đoạn trích nguồn không được Guardrails che CCCD và số điện thoại. Lambda tự che đoạn trích, kiểm thử đơn vị đạt 26/26.<br>- Lỗi 2: tài khoản quản lý hỏi câu của ca 17 bị trả lời không tìm thấy, vì đoạn cần tìm bị đẩy khỏi kết quả truy xuất. Tăng số đoạn truy xuất từ 7 lên 10, chạy lại đạt 28/28 (nhân viên) và 14/14 (quản lý), khoảng 4.580 token đầu vào mỗi câu.<br>- Bài Workshop chỉ còn 3 chỗ chờ bổ sung: video demo, ảnh chi phí thực tế, ảnh Billing sau dọn dẹp. | [Bedrock KB – cấu hình truy vấn](https://docs.aws.amazon.com/bedrock/latest/userguide/kb-test-config.html)<br>[Lambda timeout](https://docs.aws.amazon.com/lambda/latest/dg/configuration-timeout.html)<br>[CORS cho HTTP API](https://docs.aws.amazon.com/apigateway/latest/developerguide/http-api-cors.html)<br>[CloudFront invalidation](https://docs.aws.amazon.com/AmazonCloudFront/latest/DeveloperGuide/Invalidation.html)<br>[Workshop mục 5.8](../../5-workshop/5.8-testing/) |
| Thứ 5, 3/12/2026 | - Cập nhật mục 3.2: tên bài và tóm tắt Blog 2. | - Blog 2 "S3 private + CloudFront OAC: sửa file vẫn thấy bản cũ, thiếu file lại báo 403" được duyệt trên nhóm AWS Study Group. | [Cập nhật nội dung trên CloudFront](https://docs.aws.amazon.com/AmazonCloudFront/latest/DeveloperGuide/UpdatingExistingObjects.html)<br>[Lỗi 403 khi thiếu s3:ListBucket](https://repost.aws/knowledge-center/cloudfront-single-page-application) |
| Thứ 6, 4/12/2026 | - Lên văn phòng.<br>- Đọc trang quy định của FCAJ: check-in và check-out, chuyên cần, nội dung bắt buộc của báo cáo.<br>- Hoàn thiện Proposal: thêm mục tiêu và phạm vi theo nội dung bắt buộc.<br>- Viết worklog các tuần.<br>- Chuẩn bị cho phần thi Build Time ngày 5/12: đọc đề, cách chấm, quy trình AgentWorks, cài công cụ. | - Nắm quy định chuyên cần: buổi lên văn phòng chỉ được tính khi có cả check-in và check-out trên Portal.<br>- Proposal có đủ các phần bắt buộc.<br>- Có kế hoạch thi và checklist cài đặt. | [Check-in và check-out](https://hcm-rules.awsfcaj.com/instructions/attendance)<br>[Quy định chuyên cần](https://hcm-rules.awsfcaj.com/regulations/diligence)<br>[Nội dung báo cáo](https://hcm-rules.awsfcaj.com/project/content)<br>[Đề thi Build Time](https://github.com/kenzy-tran/take-ownership-challenge) |
| Thứ 7, 5/12/2026 (dự kiến) | - Tham gia AWS re:Invent 2026 Watch & Build Party tại Bitexco: Watch Party về Kiro, bài nói về Kiro và AI-SDLC, thi Build Time 90 phút. | (Cập nhật sau sự kiện) | [Trang sự kiện](https://luma.com/2ji5zv18) |
| Chủ nhật, 6/12/2026 (dự kiến) | - Đăng ký lịch văn phòng tuần 7–11/12 trước 17:00. | (Cập nhật sau) | [Đăng ký lên văn phòng](https://hcm-rules.awsfcaj.com/instructions/register) |

### Kết quả đạt được tuần 8

- Phần mở rộng chạy trên hệ thống thật: đăng nhập, phân quyền tài liệu theo vai trò, Guardrails, giới hạn câu hỏi, 👍/👎, tự Sync, đọc PDF scan, WAF.
- Kiểm thử trên hệ thống thật tìm và sửa được 2 lỗi; bộ kiểm thử đạt 28/28 (nhân viên) và 14/14 (quản lý).
- Đăng được 2/3 blog.
- Bài Workshop chỉ còn 3 chỗ chờ bổ sung.

### Khó khăn và cách giải quyết

- Kiểm tra bám nguồn của Guardrails chặn nhầm câu trả lời tiếng Việt. Cách giải quyết: tắt tính năng này, ghi lại số đo trong mục 5.9 và phần chi phí.
- Guardrails chỉ che câu trả lời, không che đoạn trích nguồn. Cách giải quyết: Lambda tự che CCCD và số điện thoại trong đoạn trích bằng đúng hai biểu thức chính quy đã đặt cho Guardrail.
- Thêm tài liệu chỉ dành cho quản lý làm tài khoản quản lý mất kết quả ở một câu hỏi chung. Cách giải quyết: tăng số đoạn truy xuất lên 10, chấp nhận chi phí tăng khoảng 1,7 USD/tháng.

Ghi chú: tuần này mình dùng trợ lý AI (Claude) hỗ trợ viết code, tài liệu mẫu, sơ đồ, chạy kiểm thử và soạn nháp blog.
