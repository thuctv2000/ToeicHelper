# Contract: Pronunciation Assessment API (Shadowing Premium)

Backend proxy cho tính năng chấm phát âm premium trong Shadowing. Client (iOS) gửi bản ghi âm
người dùng đọc theo câu gốc; backend gọi Azure Speech Pronunciation Assessment API (key Azure
nằm ở backend, client không bao giờ thấy) rồi trả kết quả chuẩn hoá về cho client.

Đây là WP5 (cuối cùng) của tính năng Shadowing. Backend **chưa tồn tại** tại thời điểm viết tài
liệu này — client đã implement sẵn theo contract dưới đây và luôn fallback êm về chấm điểm cục
bộ (LCS) khi endpoint chưa có / lỗi / mạng chập chờn, nên có thể triển khai backend độc lập,
không chặn release client.

## Endpoint

```
POST /api/v1/me/pronunciation/assess
```

Cùng base URL với các endpoint `/me/*` khác của backend Listening hiện có. Client lấy base URL
qua `APIConfig.baseURL` ([APIConfig.swift](../ToeicHelper/Services/APIConfig.swift)): mặc định theo
build config — DEBUG → `http://localhost:8080`, RELEASE → `https://toeic-api.zipmaster.cc` — và có
thể override runtime bằng `UserDefaults["listeningAPIBaseURL"]` (giá trị này thắng mặc định).

## Auth

Giống các endpoint `/me/*` hiện có: header `Authorization: Bearer <Firebase ID token>`.
Backend verify token qua Firebase Admin SDK, lấy `uid` để định danh người dùng (dùng cho
rate-limit / theo dõi usage Azure nếu cần — không bắt buộc lưu trữ audio).

## Request

`Content-Type: multipart/form-data; boundary=...`

| Field | Kiểu | Bắt buộc | Mô tả |
|---|---|---|---|
| `audio` | file | có | File WAV: PCM 16-bit, mono, 16kHz, little-endian. Client convert từ bản ghi gốc (thường 48kHz float, định dạng của `AVAudioEngine.inputNode`) sang định dạng này trước khi gửi — đây cũng chính là định dạng Azure Speech SDK yêu cầu, nên backend có thể forward gần như nguyên trạng. `Content-Type` phần này là `audio/wav`. |
| `reference_text` | text | có | Câu gốc (tiếng Anh) mà người dùng đang luyện đọc theo — dùng làm reference text cho Azure Pronunciation Assessment. |

Client set timeout **15 giây** cho request này — nếu backend cần xử lý lâu hơn (Azure chậm),
nên trả lỗi sớm hơn ngưỡng đó thay vì để client timeout giữa chừng.

## Response — 200 OK

`Content-Type: application/json`, tất cả field dùng `snake_case`.

```json
{
  "transcript": "I have a meeting at nine",
  "score": 87,
  "fluency_score": 90,
  "words": [
    { "word": "I", "accuracy": 98.0, "error_type": "None" },
    { "word": "have", "accuracy": 92.0, "error_type": "None" },
    { "word": "a", "accuracy": 85.0, "error_type": "None" },
    { "word": "meeting", "accuracy": 55.0, "error_type": "Mispronunciation" },
    { "word": "at", "accuracy": 90.0, "error_type": "None" },
    { "word": "nine", "accuracy": 20.0, "error_type": "Omission" }
  ]
}
```

| Field | Kiểu | Khoảng giá trị | Ghi chú |
|---|---|---|---|
| `transcript` | string | — | Text Azure nhận diện được từ audio (có thể khác reference text nếu người dùng đọc sai/thiếu). |
| `score` | number | 0–100 | Điểm chính xác tổng thể (`AccuracyScore` hoặc `PronScore` tổng hợp từ Azure — tuỳ backend chọn field nào phản ánh đúng nhất). Client tự chia 100 để ra thang 0–1 nội bộ. |
| `fluency_score` | number \| null | 0–100 | Điểm trôi chảy (`FluencyScore` từ Azure). Có thể null nếu Azure không trả (ví dụ audio quá ngắn). |
| `words` | array | — | Điểm từng từ theo thứ tự xuất hiện trong `reference_text`. |
| `words[].word` | string | — | Từ trong câu gốc (giữ nguyên spelling từ reference text, không phải từ transcript nhận diện được). |
| `words[].accuracy` | number | 0–100 | `AccuracyScore` của Azure cho từ này. |
| `words[].error_type` | string | — | Giá trị Azure trả nguyên văn: `"None"`, `"Mispronunciation"`, `"Omission"`, `"Insertion"`, `"UnexpectedBreak"`, `"MissingBreak"`, `"Monotone"`. Client coi từ là "matched" khi `error_type == "None" && accuracy >= 60`. |

## Error codes

| Code | Khi nào | Body gợi ý |
|---|---|---|
| `400` | Audio hỏng / không decode được / không đúng định dạng WAV | `{ "error": "invalid_audio" }` |
| `413` | Audio dài quá 30 giây | `{ "error": "audio_too_long", "max_seconds": 30 }` |
| `401` | Thiếu/hết hạn Firebase ID token | `{ "error": "unauthorized" }` |
| `502` | Azure Speech API lỗi hoặc timeout | `{ "error": "azure_error" }` |

Client xử lý **mọi** lỗi (network, non-2xx ở bất kỳ mã nào, JSON decode sai, lỗi convert audio
phía client) theo cùng một cách: log rồi fallback về chấm điểm cục bộ (so khớp transcript bằng
LCS, không cần audio). Vì vậy backend không cần cố gắng "cứu" response — trả lỗi rõ ràng đúng mã
là đủ, client luôn có đường lui.

## Ghi chú triển khai phía backend

- Dùng **Azure Speech Pronunciation Assessment API** (REST hoặc Speech SDK), truyền
  `ReferenceText` = `reference_text` từ request, `GradingSystem = HundredMark`,
  `Granularity = Phoneme` hoặc `Word` (tối thiểu cần điểm theo từ), `EnableMiscue = true` nếu
  muốn nhận diện Omission/Insertion tốt hơn.
- Audio input cho Azure Speech SDK cần PCM 16-bit/16kHz/mono — client đã gửi đúng định dạng này
  nên backend có thể forward thẳng, không cần convert lại.
- Azure Speech key/region cấu hình qua biến môi trường phía backend, **không bao giờ** lộ ra
  client.
- Region gợi ý: chọn region gần user nhất có hỗ trợ Pronunciation Assessment (ví dụ
  `southeastasia` cho user Việt Nam) để giảm latency.
- Pricing note: Pronunciation Assessment tính phí theo audio-giây xử lý (tier riêng, đắt hơn
  Speech-to-Text thường một chút) — nên giới hạn độ dài audio (khớp với lỗi `413` ở trên, 30
  giây/câu là đủ cho một câu shadowing) để kiểm soát chi phí, và cân nhắc rate-limit theo `uid`.
