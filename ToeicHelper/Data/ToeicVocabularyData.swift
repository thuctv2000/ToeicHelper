import Foundation

struct ToeicWord {
    let english: String
    let vietnamese: String
    let phonetic: String
    let category: String
    let example: String
}

// MARK: - Essential TOEIC Vocabulary (600+ words across 13 key topics)
// These words are carefully selected to maximize TOEIC score coverage.

enum ToeicVocabularyData {

    static let allWords: [ToeicWord] = contracts + marketing + warranty + businessPlanning +
        conferences + computers + officeTechnology + officeProcedures + electronics +
        correspondences + jobAdvertising + hiring + salariesBenefits + promotions +
        shopping + ordering + shipping + invoices + inventory + banking + accounting +
        investments + taxes + financialStatements + property + boardMeetings +
        quality + manufacturing + productDevelopment + restaurants + cooking +
        events + travel + airlines + trainStations + hotels + carRentals +
        movies + theater + music + media + doctor + dentist + health + hospitals

    // MARK: - 1. Contracts & Agreements
    static let contracts: [ToeicWord] = [
        ToeicWord(english: "agreement", vietnamese: "thỏa thuận, hợp đồng", phonetic: "/əˈɡriːmənt/", category: "Contracts", example: "Both parties signed the agreement."),
        ToeicWord(english: "negotiate", vietnamese: "đàm phán, thương lượng", phonetic: "/nɪˈɡoʊʃieɪt/", category: "Contracts", example: "We need to negotiate better terms."),
        ToeicWord(english: "obligate", vietnamese: "bắt buộc, ràng buộc", phonetic: "/ˈɑːblɪɡeɪt/", category: "Contracts", example: "The contract obligates both parties."),
        ToeicWord(english: "resolve", vietnamese: "giải quyết", phonetic: "/rɪˈzɑːlv/", category: "Contracts", example: "We resolved the dispute quickly."),
        ToeicWord(english: "specify", vietnamese: "chỉ rõ, ghi rõ", phonetic: "/ˈspesɪfaɪ/", category: "Contracts", example: "Please specify the delivery date."),
        ToeicWord(english: "terms", vietnamese: "điều khoản", phonetic: "/tɜːrmz/", category: "Contracts", example: "Read the terms carefully."),
        ToeicWord(english: "provision", vietnamese: "điều khoản, quy định", phonetic: "/prəˈvɪʒən/", category: "Contracts", example: "The provision covers liability issues."),
        ToeicWord(english: "clause", vietnamese: "điều khoản (trong hợp đồng)", phonetic: "/klɔːz/", category: "Contracts", example: "The termination clause is clear."),
        ToeicWord(english: "binding", vietnamese: "ràng buộc (pháp lý)", phonetic: "/ˈbaɪndɪŋ/", category: "Contracts", example: "This is a legally binding contract."),
        ToeicWord(english: "comply", vietnamese: "tuân thủ", phonetic: "/kəmˈplaɪ/", category: "Contracts", example: "All employees must comply with regulations."),
        ToeicWord(english: "amendment", vietnamese: "sửa đổi, bổ sung", phonetic: "/əˈmendmənt/", category: "Contracts", example: "An amendment was added to the contract."),
        ToeicWord(english: "terminate", vietnamese: "chấm dứt", phonetic: "/ˈtɜːrmɪneɪt/", category: "Contracts", example: "Either party may terminate the agreement."),
    ]

    // MARK: - 2. Marketing & Advertising
    static let marketing: [ToeicWord] = [
        ToeicWord(english: "attract", vietnamese: "thu hút", phonetic: "/əˈtrækt/", category: "Marketing", example: "The ad attracted many customers."),
        ToeicWord(english: "compare", vietnamese: "so sánh", phonetic: "/kəmˈper/", category: "Marketing", example: "Compare prices before buying."),
        ToeicWord(english: "consume", vietnamese: "tiêu dùng, tiêu thụ", phonetic: "/kənˈsuːm/", category: "Marketing", example: "Consumers demand higher quality."),
        ToeicWord(english: "convince", vietnamese: "thuyết phục", phonetic: "/kənˈvɪns/", category: "Marketing", example: "The presentation convinced investors."),
        ToeicWord(english: "currently", vietnamese: "hiện tại, hiện nay", phonetic: "/ˈkɜːrəntli/", category: "Marketing", example: "We currently serve 500 clients."),
        ToeicWord(english: "inspire", vietnamese: "truyền cảm hứng", phonetic: "/ɪnˈspaɪər/", category: "Marketing", example: "The campaign inspired brand loyalty."),
        ToeicWord(english: "market", vietnamese: "thị trường, tiếp thị", phonetic: "/ˈmɑːrkɪt/", category: "Marketing", example: "The market is highly competitive."),
        ToeicWord(english: "persuade", vietnamese: "thuyết phục", phonetic: "/pərˈsweɪd/", category: "Marketing", example: "We persuaded them to sign the deal."),
        ToeicWord(english: "promote", vietnamese: "quảng bá, thăng chức", phonetic: "/prəˈmoʊt/", category: "Marketing", example: "We promote our products online."),
        ToeicWord(english: "strategy", vietnamese: "chiến lược", phonetic: "/ˈstrætədʒi/", category: "Marketing", example: "Our marketing strategy is effective."),
        ToeicWord(english: "target", vietnamese: "mục tiêu, nhắm đến", phonetic: "/ˈtɑːrɡɪt/", category: "Marketing", example: "We target young professionals."),
        ToeicWord(english: "launch", vietnamese: "ra mắt, khởi động", phonetic: "/lɔːntʃ/", category: "Marketing", example: "We will launch the product next month."),
        ToeicWord(english: "campaign", vietnamese: "chiến dịch", phonetic: "/kæmˈpeɪn/", category: "Marketing", example: "The advertising campaign was successful."),
        ToeicWord(english: "brand", vietnamese: "thương hiệu", phonetic: "/brænd/", category: "Marketing", example: "Our brand recognition has improved."),
    ]

    // MARK: - 3. Warranty & Guarantees
    static let warranty: [ToeicWord] = [
        ToeicWord(english: "characteristic", vietnamese: "đặc điểm, đặc tính", phonetic: "/ˌkærəktəˈrɪstɪk/", category: "Warranty", example: "Quality is a key characteristic."),
        ToeicWord(english: "consequence", vietnamese: "hậu quả, kết quả", phonetic: "/ˈkɑːnsɪkwens/", category: "Warranty", example: "Consider the consequences of the decision."),
        ToeicWord(english: "expire", vietnamese: "hết hạn", phonetic: "/ɪkˈspaɪər/", category: "Warranty", example: "The warranty expires next month."),
        ToeicWord(english: "frequently", vietnamese: "thường xuyên", phonetic: "/ˈfriːkwəntli/", category: "Warranty", example: "This issue occurs frequently."),
        ToeicWord(english: "imply", vietnamese: "ngụ ý, ám chỉ", phonetic: "/ɪmˈplaɪ/", category: "Warranty", example: "The warranty implies full coverage."),
        ToeicWord(english: "promise", vietnamese: "hứa, cam kết", phonetic: "/ˈprɑːmɪs/", category: "Warranty", example: "We promise quality service."),
        ToeicWord(english: "protect", vietnamese: "bảo vệ", phonetic: "/prəˈtekt/", category: "Warranty", example: "The warranty protects your purchase."),
        ToeicWord(english: "reputation", vietnamese: "danh tiếng, uy tín", phonetic: "/ˌrepjəˈteɪʃn/", category: "Warranty", example: "Our reputation depends on quality."),
        ToeicWord(english: "require", vietnamese: "yêu cầu, đòi hỏi", phonetic: "/rɪˈkwaɪər/", category: "Warranty", example: "A receipt is required for returns."),
        ToeicWord(english: "defective", vietnamese: "bị lỗi, có khuyết điểm", phonetic: "/dɪˈfektɪv/", category: "Warranty", example: "Return any defective items."),
    ]

    // MARK: - 4. Business Planning
    static let businessPlanning: [ToeicWord] = [
        ToeicWord(english: "accomplish", vietnamese: "hoàn thành, đạt được", phonetic: "/əˈkɑːmplɪʃ/", category: "Business Planning", example: "We accomplished all our goals."),
        ToeicWord(english: "anticipate", vietnamese: "dự đoán, lường trước", phonetic: "/ænˈtɪsɪpeɪt/", category: "Business Planning", example: "We anticipate strong growth."),
        ToeicWord(english: "implement", vietnamese: "thực hiện, triển khai", phonetic: "/ˈɪmplɪment/", category: "Business Planning", example: "We will implement the plan next quarter."),
        ToeicWord(english: "objective", vietnamese: "mục tiêu", phonetic: "/əbˈdʒektɪv/", category: "Business Planning", example: "Our main objective is profitability."),
        ToeicWord(english: "forecast", vietnamese: "dự báo", phonetic: "/ˈfɔːrkæst/", category: "Business Planning", example: "The sales forecast looks positive."),
        ToeicWord(english: "allocate", vietnamese: "phân bổ", phonetic: "/ˈæləkeɪt/", category: "Business Planning", example: "We allocate resources carefully."),
        ToeicWord(english: "priority", vietnamese: "ưu tiên", phonetic: "/praɪˈɔːrəti/", category: "Business Planning", example: "Customer satisfaction is our priority."),
        ToeicWord(english: "feasible", vietnamese: "khả thi", phonetic: "/ˈfiːzəbl/", category: "Business Planning", example: "Is this project feasible?"),
        ToeicWord(english: "evaluate", vietnamese: "đánh giá", phonetic: "/ɪˈvæljueɪt/", category: "Business Planning", example: "We evaluate performance annually."),
        ToeicWord(english: "initiative", vietnamese: "sáng kiến, đề xuất", phonetic: "/ɪˈnɪʃətɪv/", category: "Business Planning", example: "The green initiative was well received."),
    ]

    // MARK: - 5. Conferences & Events
    static let conferences: [ToeicWord] = [
        ToeicWord(english: "attend", vietnamese: "tham dự", phonetic: "/əˈtend/", category: "Conferences", example: "Please attend the meeting at 3 PM."),
        ToeicWord(english: "register", vietnamese: "đăng ký", phonetic: "/ˈredʒɪstər/", category: "Conferences", example: "Register online before Friday."),
        ToeicWord(english: "arrangement", vietnamese: "sự sắp xếp", phonetic: "/əˈreɪndʒmənt/", category: "Conferences", example: "The arrangements are complete."),
        ToeicWord(english: "facilitate", vietnamese: "tạo điều kiện", phonetic: "/fəˈsɪlɪteɪt/", category: "Conferences", example: "We facilitate productive discussions."),
        ToeicWord(english: "hold", vietnamese: "tổ chức, giữ", phonetic: "/hoʊld/", category: "Conferences", example: "The conference was held in June."),
        ToeicWord(english: "location", vietnamese: "địa điểm", phonetic: "/loʊˈkeɪʃn/", category: "Conferences", example: "The location is downtown."),
        ToeicWord(english: "participate", vietnamese: "tham gia", phonetic: "/pɑːrˈtɪsɪpeɪt/", category: "Conferences", example: "Over 200 people participated."),
        ToeicWord(english: "session", vietnamese: "phiên, buổi", phonetic: "/ˈseʃn/", category: "Conferences", example: "The morning session starts at 9 AM."),
        ToeicWord(english: "keynote", vietnamese: "bài phát biểu chính", phonetic: "/ˈkiːnoʊt/", category: "Conferences", example: "The keynote speaker was inspiring."),
        ToeicWord(english: "agenda", vietnamese: "chương trình nghị sự", phonetic: "/əˈdʒendə/", category: "Conferences", example: "Here is today's agenda."),
    ]

    // MARK: - 6. Computers & Technology
    static let computers: [ToeicWord] = [
        ToeicWord(english: "access", vietnamese: "truy cập, quyền truy cập", phonetic: "/ˈækses/", category: "Technology", example: "You need a password to access the system."),
        ToeicWord(english: "delete", vietnamese: "xóa", phonetic: "/dɪˈliːt/", category: "Technology", example: "Delete unnecessary files."),
        ToeicWord(english: "display", vietnamese: "hiển thị, màn hình", phonetic: "/dɪˈspleɪ/", category: "Technology", example: "The data is displayed on screen."),
        ToeicWord(english: "duplicate", vietnamese: "sao chép, nhân bản", phonetic: "/ˈduːplɪkeɪt/", category: "Technology", example: "Duplicate the file as a backup."),
        ToeicWord(english: "network", vietnamese: "mạng lưới", phonetic: "/ˈnetwɜːrk/", category: "Technology", example: "The network is down today."),
        ToeicWord(english: "software", vietnamese: "phần mềm", phonetic: "/ˈsɔːftwer/", category: "Technology", example: "Install the latest software update."),
        ToeicWord(english: "upgrade", vietnamese: "nâng cấp", phonetic: "/ʌpˈɡreɪd/", category: "Technology", example: "We need to upgrade our servers."),
        ToeicWord(english: "database", vietnamese: "cơ sở dữ liệu", phonetic: "/ˈdeɪtəbeɪs/", category: "Technology", example: "The database stores customer info."),
        ToeicWord(english: "compatible", vietnamese: "tương thích", phonetic: "/kəmˈpætəbl/", category: "Technology", example: "Is this compatible with our system?"),
        ToeicWord(english: "malfunction", vietnamese: "trục trặc, hỏng", phonetic: "/mælˈfʌŋkʃn/", category: "Technology", example: "The printer malfunctioned again."),
    ]

    // MARK: - 7. Office Technology & Equipment
    static let officeTechnology: [ToeicWord] = [
        ToeicWord(english: "capacity", vietnamese: "công suất, sức chứa", phonetic: "/kəˈpæsəti/", category: "Office", example: "The room has a capacity of 50."),
        ToeicWord(english: "durable", vietnamese: "bền, lâu bền", phonetic: "/ˈdʊrəbl/", category: "Office", example: "This material is very durable."),
        ToeicWord(english: "efficient", vietnamese: "hiệu quả", phonetic: "/ɪˈfɪʃnt/", category: "Office", example: "The new system is more efficient."),
        ToeicWord(english: "equipment", vietnamese: "thiết bị", phonetic: "/ɪˈkwɪpmənt/", category: "Office", example: "New equipment was installed."),
        ToeicWord(english: "feature", vietnamese: "tính năng, đặc điểm", phonetic: "/ˈfiːtʃər/", category: "Office", example: "This model has many features."),
        ToeicWord(english: "install", vietnamese: "cài đặt, lắp đặt", phonetic: "/ɪnˈstɔːl/", category: "Office", example: "Install the printer driver first."),
        ToeicWord(english: "maintenance", vietnamese: "bảo trì, bảo dưỡng", phonetic: "/ˈmeɪntənəns/", category: "Office", example: "Regular maintenance is essential."),
        ToeicWord(english: "operate", vietnamese: "vận hành, điều khiển", phonetic: "/ˈɑːpəreɪt/", category: "Office", example: "Learn how to operate the machine."),
        ToeicWord(english: "replace", vietnamese: "thay thế", phonetic: "/rɪˈpleɪs/", category: "Office", example: "Replace the toner cartridge."),
        ToeicWord(english: "specification", vietnamese: "thông số kỹ thuật", phonetic: "/ˌspesɪfɪˈkeɪʃn/", category: "Office", example: "Check the product specifications."),
    ]

    // MARK: - 8. Office Procedures
    static let officeProcedures: [ToeicWord] = [
        ToeicWord(english: "appreciate", vietnamese: "đánh giá cao, trân trọng", phonetic: "/əˈpriːʃieɪt/", category: "Office Procedures", example: "We appreciate your feedback."),
        ToeicWord(english: "approve", vietnamese: "chấp thuận, phê duyệt", phonetic: "/əˈpruːv/", category: "Office Procedures", example: "The manager approved the request."),
        ToeicWord(english: "deadline", vietnamese: "hạn chót", phonetic: "/ˈdedlaɪn/", category: "Office Procedures", example: "The deadline is next Friday."),
        ToeicWord(english: "inform", vietnamese: "thông báo", phonetic: "/ɪnˈfɔːrm/", category: "Office Procedures", example: "Please inform us of any changes."),
        ToeicWord(english: "memo", vietnamese: "bản ghi nhớ", phonetic: "/ˈmemoʊ/", category: "Office Procedures", example: "Read the memo from HR."),
        ToeicWord(english: "procedure", vietnamese: "quy trình, thủ tục", phonetic: "/prəˈsiːdʒər/", category: "Office Procedures", example: "Follow the standard procedure."),
        ToeicWord(english: "recur", vietnamese: "tái diễn, lặp lại", phonetic: "/rɪˈkɜːr/", category: "Office Procedures", example: "This issue keeps recurring."),
        ToeicWord(english: "sincerely", vietnamese: "chân thành", phonetic: "/sɪnˈsɪrli/", category: "Office Procedures", example: "Yours sincerely, John."),
        ToeicWord(english: "submit", vietnamese: "nộp, gửi", phonetic: "/səbˈmɪt/", category: "Office Procedures", example: "Submit the report by Monday."),
        ToeicWord(english: "supervise", vietnamese: "giám sát", phonetic: "/ˈsuːpərvaɪz/", category: "Office Procedures", example: "She supervises a team of ten."),
    ]

    // MARK: - 9. Electronics
    static let electronics: [ToeicWord] = [
        ToeicWord(english: "broadcast", vietnamese: "phát sóng, truyền hình", phonetic: "/ˈbrɔːdkæst/", category: "Electronics", example: "The event was broadcast live."),
        ToeicWord(english: "connect", vietnamese: "kết nối", phonetic: "/kəˈnekt/", category: "Electronics", example: "Connect the cable to the port."),
        ToeicWord(english: "device", vietnamese: "thiết bị", phonetic: "/dɪˈvaɪs/", category: "Electronics", example: "This device is user-friendly."),
        ToeicWord(english: "detect", vietnamese: "phát hiện", phonetic: "/dɪˈtekt/", category: "Electronics", example: "The sensor detects motion."),
        ToeicWord(english: "portable", vietnamese: "xách tay, di động", phonetic: "/ˈpɔːrtəbl/", category: "Electronics", example: "The portable speaker is convenient."),
        ToeicWord(english: "recharge", vietnamese: "sạc lại", phonetic: "/riːˈtʃɑːrdʒ/", category: "Electronics", example: "Recharge the battery overnight."),
        ToeicWord(english: "component", vietnamese: "linh kiện, thành phần", phonetic: "/kəmˈpoʊnənt/", category: "Electronics", example: "Replace the faulty component."),
        ToeicWord(english: "innovative", vietnamese: "sáng tạo, đổi mới", phonetic: "/ˈɪnəveɪtɪv/", category: "Electronics", example: "This is an innovative design."),
    ]

    // MARK: - 10. Correspondences
    static let correspondences: [ToeicWord] = [
        ToeicWord(english: "apologize", vietnamese: "xin lỗi", phonetic: "/əˈpɑːlədʒaɪz/", category: "Correspondences", example: "We apologize for the inconvenience."),
        ToeicWord(english: "sincerely", vietnamese: "chân thành", phonetic: "/sɪnˈsɪrli/", category: "Correspondences", example: "Yours sincerely, the management."),
        ToeicWord(english: "inquiry", vietnamese: "yêu cầu, câu hỏi", phonetic: "/ɪnˈkwaɪəri/", category: "Correspondences", example: "Thank you for your inquiry."),
        ToeicWord(english: "notify", vietnamese: "thông báo", phonetic: "/ˈnoʊtɪfaɪ/", category: "Correspondences", example: "We will notify you by email."),
        ToeicWord(english: "respond", vietnamese: "phản hồi, đáp lại", phonetic: "/rɪˈspɑːnd/", category: "Correspondences", example: "Please respond within 24 hours."),
        ToeicWord(english: "sincerely", vietnamese: "chân thành", phonetic: "/sɪnˈsɪrli/", category: "Correspondences", example: "Sincerely yours, Jane."),
        ToeicWord(english: "acknowledge", vietnamese: "xác nhận, công nhận", phonetic: "/əkˈnɑːlɪdʒ/", category: "Correspondences", example: "Please acknowledge receipt of this email."),
        ToeicWord(english: "enclose", vietnamese: "đính kèm", phonetic: "/ɪnˈkloʊz/", category: "Correspondences", example: "Please find the enclosed documents."),
        ToeicWord(english: "regarding", vietnamese: "về việc, liên quan đến", phonetic: "/rɪˈɡɑːrdɪŋ/", category: "Correspondences", example: "Regarding your recent order..."),
        ToeicWord(english: "forward", vietnamese: "chuyển tiếp", phonetic: "/ˈfɔːrwərd/", category: "Correspondences", example: "Please forward this to the team."),
    ]

    // MARK: - 11. Job Advertising & Recruiting
    static let jobAdvertising: [ToeicWord] = [
        ToeicWord(english: "applicant", vietnamese: "ứng viên", phonetic: "/ˈæplɪkənt/", category: "Recruiting", example: "We received 50 applicants."),
        ToeicWord(english: "candidate", vietnamese: "ứng cử viên", phonetic: "/ˈkændɪdət/", category: "Recruiting", example: "She is a strong candidate."),
        ToeicWord(english: "qualification", vietnamese: "bằng cấp, năng lực", phonetic: "/ˌkwɑːlɪfɪˈkeɪʃn/", category: "Recruiting", example: "List your qualifications here."),
        ToeicWord(english: "resume", vietnamese: "sơ yếu lý lịch", phonetic: "/ˈrezəmeɪ/", category: "Recruiting", example: "Submit your resume online."),
        ToeicWord(english: "recruit", vietnamese: "tuyển dụng", phonetic: "/rɪˈkruːt/", category: "Recruiting", example: "We are recruiting new staff."),
        ToeicWord(english: "vacancy", vietnamese: "vị trí trống", phonetic: "/ˈveɪkənsi/", category: "Recruiting", example: "There is a vacancy in marketing."),
        ToeicWord(english: "eligible", vietnamese: "đủ điều kiện", phonetic: "/ˈelɪdʒəbl/", category: "Recruiting", example: "Only eligible candidates may apply."),
        ToeicWord(english: "proficiency", vietnamese: "sự thành thạo", phonetic: "/prəˈfɪʃənsi/", category: "Recruiting", example: "English proficiency is required."),
    ]

    // MARK: - 12. Hiring & Training
    static let hiring: [ToeicWord] = [
        ToeicWord(english: "conduct", vietnamese: "tiến hành, thực hiện", phonetic: "/kənˈdʌkt/", category: "Hiring", example: "We conduct interviews weekly."),
        ToeicWord(english: "experience", vietnamese: "kinh nghiệm", phonetic: "/ɪkˈspɪriəns/", category: "Hiring", example: "Five years of experience required."),
        ToeicWord(english: "interview", vietnamese: "phỏng vấn", phonetic: "/ˈɪntərvjuː/", category: "Hiring", example: "Your interview is on Thursday."),
        ToeicWord(english: "orientation", vietnamese: "buổi định hướng", phonetic: "/ˌɔːriənˈteɪʃn/", category: "Hiring", example: "New employee orientation is Monday."),
        ToeicWord(english: "probation", vietnamese: "thời gian thử việc", phonetic: "/proʊˈbeɪʃn/", category: "Hiring", example: "The probation period is 3 months."),
        ToeicWord(english: "reference", vietnamese: "người tham chiếu", phonetic: "/ˈrefərəns/", category: "Hiring", example: "Please provide two references."),
        ToeicWord(english: "training", vietnamese: "đào tạo", phonetic: "/ˈtreɪnɪŋ/", category: "Hiring", example: "Training starts next week."),
        ToeicWord(english: "mentor", vietnamese: "người hướng dẫn", phonetic: "/ˈmentɔːr/", category: "Hiring", example: "Each new hire is assigned a mentor."),
    ]

    // MARK: - 13. Salaries & Benefits
    static let salariesBenefits: [ToeicWord] = [
        ToeicWord(english: "benefit", vietnamese: "phúc lợi, lợi ích", phonetic: "/ˈbenɪfɪt/", category: "Salaries", example: "The benefits package is generous."),
        ToeicWord(english: "compensation", vietnamese: "lương thưởng, bồi thường", phonetic: "/ˌkɑːmpenˈseɪʃn/", category: "Salaries", example: "Fair compensation is important."),
        ToeicWord(english: "deduct", vietnamese: "khấu trừ", phonetic: "/dɪˈdʌkt/", category: "Salaries", example: "Taxes are deducted from your pay."),
        ToeicWord(english: "eligible", vietnamese: "đủ điều kiện", phonetic: "/ˈelɪdʒəbl/", category: "Salaries", example: "You are eligible for a raise."),
        ToeicWord(english: "pension", vietnamese: "lương hưu", phonetic: "/ˈpenʃn/", category: "Salaries", example: "The company offers a pension plan."),
        ToeicWord(english: "raise", vietnamese: "tăng lương", phonetic: "/reɪz/", category: "Salaries", example: "She received a 10% raise."),
        ToeicWord(english: "reimburse", vietnamese: "hoàn trả chi phí", phonetic: "/ˌriːɪmˈbɜːrs/", category: "Salaries", example: "We will reimburse travel expenses."),
        ToeicWord(english: "overtime", vietnamese: "làm thêm giờ", phonetic: "/ˈoʊvərtaɪm/", category: "Salaries", example: "Overtime pay is time and a half."),
    ]

    // MARK: - 14. Promotions, Pensions & Awards
    static let promotions: [ToeicWord] = [
        ToeicWord(english: "achievement", vietnamese: "thành tựu", phonetic: "/əˈtʃiːvmənt/", category: "Promotions", example: "Her achievements were recognized."),
        ToeicWord(english: "contribute", vietnamese: "đóng góp", phonetic: "/kənˈtrɪbjuːt/", category: "Promotions", example: "She contributed to the project."),
        ToeicWord(english: "dedication", vietnamese: "sự cống hiến", phonetic: "/ˌdedɪˈkeɪʃn/", category: "Promotions", example: "His dedication was admirable."),
        ToeicWord(english: "exceptional", vietnamese: "xuất sắc, ngoại lệ", phonetic: "/ɪkˈsepʃənl/", category: "Promotions", example: "She showed exceptional leadership."),
        ToeicWord(english: "merit", vietnamese: "thành tích, công lao", phonetic: "/ˈmerɪt/", category: "Promotions", example: "Promotion is based on merit."),
        ToeicWord(english: "outstanding", vietnamese: "nổi bật, xuất sắc", phonetic: "/aʊtˈstændɪŋ/", category: "Promotions", example: "He did an outstanding job."),
        ToeicWord(english: "retire", vietnamese: "nghỉ hưu", phonetic: "/rɪˈtaɪər/", category: "Promotions", example: "She plans to retire at 60."),
        ToeicWord(english: "senior", vietnamese: "cấp cao, thâm niên", phonetic: "/ˈsiːniər/", category: "Promotions", example: "He is a senior manager."),
    ]

    // MARK: - 15. Shopping & Retail
    static let shopping: [ToeicWord] = [
        ToeicWord(english: "bargain", vietnamese: "mặc cả, món hời", phonetic: "/ˈbɑːrɡən/", category: "Shopping", example: "I found a great bargain."),
        ToeicWord(english: "discount", vietnamese: "giảm giá", phonetic: "/ˈdɪskaʊnt/", category: "Shopping", example: "We offer a 20% discount."),
        ToeicWord(english: "merchandise", vietnamese: "hàng hóa", phonetic: "/ˈmɜːrtʃəndaɪz/", category: "Shopping", example: "New merchandise arrives daily."),
        ToeicWord(english: "purchase", vietnamese: "mua, sự mua sắm", phonetic: "/ˈpɜːrtʃəs/", category: "Shopping", example: "Thank you for your purchase."),
        ToeicWord(english: "receipt", vietnamese: "biên lai, hóa đơn", phonetic: "/rɪˈsiːt/", category: "Shopping", example: "Keep your receipt for returns."),
        ToeicWord(english: "refund", vietnamese: "hoàn tiền", phonetic: "/ˈriːfʌnd/", category: "Shopping", example: "You can request a full refund."),
        ToeicWord(english: "retail", vietnamese: "bán lẻ", phonetic: "/ˈriːteɪl/", category: "Shopping", example: "The retail price is $50."),
        ToeicWord(english: "exchange", vietnamese: "đổi hàng, trao đổi", phonetic: "/ɪksˈtʃeɪndʒ/", category: "Shopping", example: "You can exchange within 30 days."),
    ]

    // MARK: - 16. Ordering Supplies
    static let ordering: [ToeicWord] = [
        ToeicWord(english: "essential", vietnamese: "thiết yếu", phonetic: "/ɪˈsenʃl/", category: "Ordering", example: "These supplies are essential."),
        ToeicWord(english: "fulfill", vietnamese: "hoàn thành, thực hiện", phonetic: "/fʊlˈfɪl/", category: "Ordering", example: "We fulfilled all orders on time."),
        ToeicWord(english: "obtain", vietnamese: "có được, đạt được", phonetic: "/əbˈteɪn/", category: "Ordering", example: "Obtain approval before ordering."),
        ToeicWord(english: "quantity", vietnamese: "số lượng", phonetic: "/ˈkwɑːntəti/", category: "Ordering", example: "Order a large quantity for a discount."),
        ToeicWord(english: "request", vietnamese: "yêu cầu", phonetic: "/rɪˈkwest/", category: "Ordering", example: "We request immediate delivery."),
        ToeicWord(english: "stock", vietnamese: "hàng tồn kho", phonetic: "/stɑːk/", category: "Ordering", example: "The item is out of stock."),
        ToeicWord(english: "supplier", vietnamese: "nhà cung cấp", phonetic: "/səˈplaɪər/", category: "Ordering", example: "Contact the supplier for quotes."),
        ToeicWord(english: "catalog", vietnamese: "danh mục, catalog", phonetic: "/ˈkætəlɒɡ/", category: "Ordering", example: "Browse our product catalog."),
    ]

    // MARK: - 17. Shipping
    static let shipping: [ToeicWord] = [
        ToeicWord(english: "cargo", vietnamese: "hàng hóa (vận chuyển)", phonetic: "/ˈkɑːrɡoʊ/", category: "Shipping", example: "The cargo arrived safely."),
        ToeicWord(english: "deliver", vietnamese: "giao hàng", phonetic: "/dɪˈlɪvər/", category: "Shipping", example: "We deliver within 3 days."),
        ToeicWord(english: "dispatch", vietnamese: "gửi đi, phái đi", phonetic: "/dɪˈspætʃ/", category: "Shipping", example: "The order was dispatched today."),
        ToeicWord(english: "express", vietnamese: "chuyển phát nhanh", phonetic: "/ɪkˈspres/", category: "Shipping", example: "Choose express shipping."),
        ToeicWord(english: "shipment", vietnamese: "lô hàng", phonetic: "/ˈʃɪpmənt/", category: "Shipping", example: "Your shipment is on its way."),
        ToeicWord(english: "track", vietnamese: "theo dõi", phonetic: "/træk/", category: "Shipping", example: "Track your package online."),
        ToeicWord(english: "customs", vietnamese: "hải quan", phonetic: "/ˈkʌstəmz/", category: "Shipping", example: "The goods cleared customs."),
        ToeicWord(english: "freight", vietnamese: "vận tải, cước vận chuyển", phonetic: "/freɪt/", category: "Shipping", example: "Freight charges apply for large items."),
    ]

    // MARK: - 18. Invoices & Billing
    static let invoices: [ToeicWord] = [
        ToeicWord(english: "charge", vietnamese: "tính phí, phí", phonetic: "/tʃɑːrdʒ/", category: "Invoices", example: "No additional charges apply."),
        ToeicWord(english: "due", vietnamese: "đến hạn", phonetic: "/duː/", category: "Invoices", example: "Payment is due by March 15."),
        ToeicWord(english: "estimate", vietnamese: "ước tính", phonetic: "/ˈestɪmət/", category: "Invoices", example: "We will send an estimate first."),
        ToeicWord(english: "impose", vietnamese: "áp đặt", phonetic: "/ɪmˈpoʊz/", category: "Invoices", example: "A late fee will be imposed."),
        ToeicWord(english: "outstanding", vietnamese: "chưa thanh toán", phonetic: "/aʊtˈstændɪŋ/", category: "Invoices", example: "You have an outstanding balance."),
        ToeicWord(english: "overdue", vietnamese: "quá hạn", phonetic: "/ˌoʊvərˈduː/", category: "Invoices", example: "Your payment is overdue."),
        ToeicWord(english: "owe", vietnamese: "nợ", phonetic: "/oʊ/", category: "Invoices", example: "You owe $500 for the service."),
        ToeicWord(english: "remit", vietnamese: "gửi tiền, chuyển tiền", phonetic: "/rɪˈmɪt/", category: "Invoices", example: "Please remit payment promptly."),
    ]

    // MARK: - 19. Inventory
    static let inventory: [ToeicWord] = [
        ToeicWord(english: "adjust", vietnamese: "điều chỉnh", phonetic: "/əˈdʒʌst/", category: "Inventory", example: "Adjust the inventory records."),
        ToeicWord(english: "count", vietnamese: "kiểm đếm, đếm", phonetic: "/kaʊnt/", category: "Inventory", example: "We count inventory monthly."),
        ToeicWord(english: "distribute", vietnamese: "phân phối", phonetic: "/dɪˈstrɪbjuːt/", category: "Inventory", example: "Distribute goods to all stores."),
        ToeicWord(english: "inspect", vietnamese: "kiểm tra", phonetic: "/ɪnˈspekt/", category: "Inventory", example: "Inspect all incoming shipments."),
        ToeicWord(english: "warehouse", vietnamese: "nhà kho", phonetic: "/ˈwerhaʊs/", category: "Inventory", example: "The warehouse is fully stocked."),
        ToeicWord(english: "surplus", vietnamese: "thặng dư, dư thừa", phonetic: "/ˈsɜːrpləs/", category: "Inventory", example: "We have a surplus of supplies."),
        ToeicWord(english: "shortage", vietnamese: "thiếu hụt", phonetic: "/ˈʃɔːrtɪdʒ/", category: "Inventory", example: "There is a shortage of raw materials."),
        ToeicWord(english: "replenish", vietnamese: "bổ sung, làm đầy lại", phonetic: "/rɪˈplenɪʃ/", category: "Inventory", example: "Replenish the stock before Monday."),
    ]

    // MARK: - 20. Banking
    static let banking: [ToeicWord] = [
        ToeicWord(english: "account", vietnamese: "tài khoản", phonetic: "/əˈkaʊnt/", category: "Banking", example: "Open a savings account today."),
        ToeicWord(english: "balance", vietnamese: "số dư", phonetic: "/ˈbæləns/", category: "Banking", example: "Check your account balance."),
        ToeicWord(english: "deposit", vietnamese: "gửi tiền, tiền gửi", phonetic: "/dɪˈpɑːzɪt/", category: "Banking", example: "Deposit the check at the bank."),
        ToeicWord(english: "loan", vietnamese: "khoản vay", phonetic: "/loʊn/", category: "Banking", example: "She applied for a bank loan."),
        ToeicWord(english: "mortgage", vietnamese: "thế chấp", phonetic: "/ˈmɔːrɡɪdʒ/", category: "Banking", example: "The mortgage rate is 3.5%."),
        ToeicWord(english: "transaction", vietnamese: "giao dịch", phonetic: "/trænˈzækʃn/", category: "Banking", example: "All transactions are recorded."),
        ToeicWord(english: "transfer", vietnamese: "chuyển khoản", phonetic: "/ˈtrænsfɜːr/", category: "Banking", example: "Transfer funds to the account."),
        ToeicWord(english: "withdraw", vietnamese: "rút tiền", phonetic: "/wɪðˈdrɔː/", category: "Banking", example: "Withdraw cash from the ATM."),
    ]

    // MARK: - 21. Accounting
    static let accounting: [ToeicWord] = [
        ToeicWord(english: "audit", vietnamese: "kiểm toán", phonetic: "/ˈɔːdɪt/", category: "Accounting", example: "The annual audit is next week."),
        ToeicWord(english: "budget", vietnamese: "ngân sách", phonetic: "/ˈbʌdʒɪt/", category: "Accounting", example: "Stay within the budget."),
        ToeicWord(english: "expenditure", vietnamese: "chi tiêu, chi phí", phonetic: "/ɪkˈspendɪtʃər/", category: "Accounting", example: "Track all expenditures carefully."),
        ToeicWord(english: "liability", vietnamese: "nợ phải trả, trách nhiệm", phonetic: "/ˌlaɪəˈbɪləti/", category: "Accounting", example: "Reduce the company's liabilities."),
        ToeicWord(english: "profit", vietnamese: "lợi nhuận", phonetic: "/ˈprɑːfɪt/", category: "Accounting", example: "Profits increased by 15%."),
        ToeicWord(english: "revenue", vietnamese: "doanh thu", phonetic: "/ˈrevənuː/", category: "Accounting", example: "Revenue exceeded expectations."),
        ToeicWord(english: "fiscal", vietnamese: "thuộc tài chính", phonetic: "/ˈfɪskl/", category: "Accounting", example: "The fiscal year ends in December."),
        ToeicWord(english: "reconcile", vietnamese: "đối soát, hòa giải", phonetic: "/ˈrekənsaɪl/", category: "Accounting", example: "Reconcile the accounts monthly."),
    ]

    // MARK: - 22. Investments
    static let investments: [ToeicWord] = [
        ToeicWord(english: "asset", vietnamese: "tài sản", phonetic: "/ˈæset/", category: "Investments", example: "Real estate is a valuable asset."),
        ToeicWord(english: "diversify", vietnamese: "đa dạng hóa", phonetic: "/daɪˈvɜːrsɪfaɪ/", category: "Investments", example: "Diversify your portfolio."),
        ToeicWord(english: "dividend", vietnamese: "cổ tức", phonetic: "/ˈdɪvɪdend/", category: "Investments", example: "Dividends are paid quarterly."),
        ToeicWord(english: "fund", vietnamese: "quỹ, tài trợ", phonetic: "/fʌnd/", category: "Investments", example: "Invest in a mutual fund."),
        ToeicWord(english: "portfolio", vietnamese: "danh mục đầu tư", phonetic: "/pɔːrtˈfoʊlioʊ/", category: "Investments", example: "Review your investment portfolio."),
        ToeicWord(english: "yield", vietnamese: "lợi suất, mang lại", phonetic: "/jiːld/", category: "Investments", example: "The bond yields 5% annually."),
        ToeicWord(english: "stock", vietnamese: "cổ phiếu", phonetic: "/stɑːk/", category: "Investments", example: "Buy stocks in tech companies."),
        ToeicWord(english: "return", vietnamese: "lợi nhuận, lợi tức", phonetic: "/rɪˈtɜːrn/", category: "Investments", example: "The return on investment was high."),
    ]

    // MARK: - 23. Taxes
    static let taxes: [ToeicWord] = [
        ToeicWord(english: "deduction", vietnamese: "khoản khấu trừ", phonetic: "/dɪˈdʌkʃn/", category: "Taxes", example: "Claim all eligible deductions."),
        ToeicWord(english: "exempt", vietnamese: "miễn (thuế)", phonetic: "/ɪɡˈzempt/", category: "Taxes", example: "This income is tax-exempt."),
        ToeicWord(english: "file", vietnamese: "nộp (thuế), hồ sơ", phonetic: "/faɪl/", category: "Taxes", example: "File your tax return by April."),
        ToeicWord(english: "impose", vietnamese: "áp đặt (thuế)", phonetic: "/ɪmˈpoʊz/", category: "Taxes", example: "The government imposed new taxes."),
        ToeicWord(english: "refund", vietnamese: "hoàn thuế", phonetic: "/ˈriːfʌnd/", category: "Taxes", example: "You may be eligible for a refund."),
        ToeicWord(english: "withhold", vietnamese: "khấu trừ, giữ lại", phonetic: "/wɪðˈhoʊld/", category: "Taxes", example: "Tax is withheld from your salary."),
        ToeicWord(english: "declaration", vietnamese: "khai báo, tờ khai", phonetic: "/ˌdekləˈreɪʃn/", category: "Taxes", example: "Submit your tax declaration."),
        ToeicWord(english: "penalty", vietnamese: "tiền phạt", phonetic: "/ˈpenəlti/", category: "Taxes", example: "Late filing incurs a penalty."),
    ]

    // MARK: - 24. Financial Statements
    static let financialStatements: [ToeicWord] = [
        ToeicWord(english: "accumulate", vietnamese: "tích lũy", phonetic: "/əˈkjuːmjəleɪt/", category: "Financial", example: "Interest accumulates over time."),
        ToeicWord(english: "asset", vietnamese: "tài sản", phonetic: "/ˈæset/", category: "Financial", example: "Total assets increased this year."),
        ToeicWord(english: "depreciate", vietnamese: "khấu hao, giảm giá trị", phonetic: "/dɪˈpriːʃieɪt/", category: "Financial", example: "Equipment depreciates over time."),
        ToeicWord(english: "net", vietnamese: "ròng, thực", phonetic: "/net/", category: "Financial", example: "Net profit was $2 million."),
        ToeicWord(english: "gross", vietnamese: "gộp, tổng", phonetic: "/ɡroʊs/", category: "Financial", example: "Gross revenue was $10 million."),
        ToeicWord(english: "margin", vietnamese: "biên lợi nhuận", phonetic: "/ˈmɑːrdʒɪn/", category: "Financial", example: "Our profit margin is 15%."),
        ToeicWord(english: "turnover", vietnamese: "doanh số, luân chuyển", phonetic: "/ˈtɜːrnoʊvər/", category: "Financial", example: "Annual turnover reached $5M."),
        ToeicWord(english: "forecast", vietnamese: "dự báo tài chính", phonetic: "/ˈfɔːrkæst/", category: "Financial", example: "The financial forecast is positive."),
    ]

    // MARK: - 25. Property & Housing
    static let property: [ToeicWord] = [
        ToeicWord(english: "lease", vietnamese: "hợp đồng thuê", phonetic: "/liːs/", category: "Property", example: "Sign a one-year lease."),
        ToeicWord(english: "tenant", vietnamese: "người thuê nhà", phonetic: "/ˈtenənt/", category: "Property", example: "The tenant paid rent on time."),
        ToeicWord(english: "landlord", vietnamese: "chủ nhà", phonetic: "/ˈlændlɔːrd/", category: "Property", example: "Contact the landlord for repairs."),
        ToeicWord(english: "renovate", vietnamese: "cải tạo, tu sửa", phonetic: "/ˈrenəveɪt/", category: "Property", example: "We plan to renovate the office."),
        ToeicWord(english: "premises", vietnamese: "cơ sở, mặt bằng", phonetic: "/ˈpremɪsɪz/", category: "Property", example: "No smoking on the premises."),
        ToeicWord(english: "occupancy", vietnamese: "sự chiếm giữ, công suất phòng", phonetic: "/ˈɑːkjəpənsi/", category: "Property", example: "Hotel occupancy is at 90%."),
        ToeicWord(english: "utilities", vietnamese: "tiện ích, điện nước", phonetic: "/juːˈtɪlətiz/", category: "Property", example: "Utilities are included in rent."),
        ToeicWord(english: "relocate", vietnamese: "chuyển địa điểm", phonetic: "/ˌriːˈloʊkeɪt/", category: "Property", example: "The company plans to relocate."),
    ]

    // MARK: - 26. Board Meetings & Committees
    static let boardMeetings: [ToeicWord] = [
        ToeicWord(english: "adjourn", vietnamese: "hoãn, tạm ngừng", phonetic: "/əˈdʒɜːrn/", category: "Meetings", example: "The meeting was adjourned at 5 PM."),
        ToeicWord(english: "agenda", vietnamese: "chương trình nghị sự", phonetic: "/əˈdʒendə/", category: "Meetings", example: "The first item on the agenda."),
        ToeicWord(english: "consensus", vietnamese: "sự đồng thuận", phonetic: "/kənˈsensəs/", category: "Meetings", example: "We reached a consensus."),
        ToeicWord(english: "minutes", vietnamese: "biên bản cuộc họp", phonetic: "/ˈmɪnɪts/", category: "Meetings", example: "Read the minutes from last meeting."),
        ToeicWord(english: "motion", vietnamese: "đề nghị, kiến nghị", phonetic: "/ˈmoʊʃn/", category: "Meetings", example: "A motion was put to a vote."),
        ToeicWord(english: "propose", vietnamese: "đề xuất", phonetic: "/prəˈpoʊz/", category: "Meetings", example: "I propose we extend the deadline."),
        ToeicWord(english: "unanimous", vietnamese: "nhất trí, đồng lòng", phonetic: "/juˈnænɪməs/", category: "Meetings", example: "The decision was unanimous."),
        ToeicWord(english: "delegate", vietnamese: "ủy quyền, đại biểu", phonetic: "/ˈdelɪɡət/", category: "Meetings", example: "Delegate tasks to your team."),
    ]

    // MARK: - 27. Quality Control
    static let quality: [ToeicWord] = [
        ToeicWord(english: "defect", vietnamese: "khuyết điểm, lỗi", phonetic: "/ˈdiːfekt/", category: "Quality", example: "Check products for defects."),
        ToeicWord(english: "inspect", vietnamese: "kiểm tra", phonetic: "/ɪnˈspekt/", category: "Quality", example: "Inspect each item carefully."),
        ToeicWord(english: "standard", vietnamese: "tiêu chuẩn", phonetic: "/ˈstændərd/", category: "Quality", example: "Meet the quality standards."),
        ToeicWord(english: "comply", vietnamese: "tuân thủ", phonetic: "/kəmˈplaɪ/", category: "Quality", example: "Comply with safety regulations."),
        ToeicWord(english: "assurance", vietnamese: "sự đảm bảo", phonetic: "/əˈʃʊrəns/", category: "Quality", example: "Quality assurance is our focus."),
        ToeicWord(english: "tolerance", vietnamese: "dung sai, mức cho phép", phonetic: "/ˈtɑːlərəns/", category: "Quality", example: "The tolerance level is very low."),
        ToeicWord(english: "benchmark", vietnamese: "tiêu chuẩn đánh giá", phonetic: "/ˈbentʃmɑːrk/", category: "Quality", example: "Set benchmarks for performance."),
        ToeicWord(english: "certify", vietnamese: "chứng nhận", phonetic: "/ˈsɜːrtɪfaɪ/", category: "Quality", example: "The product is certified safe."),
    ]

    // MARK: - 28. Manufacturing & Production
    static let manufacturing: [ToeicWord] = [
        ToeicWord(english: "assemble", vietnamese: "lắp ráp", phonetic: "/əˈsembl/", category: "Manufacturing", example: "Assemble the parts carefully."),
        ToeicWord(english: "capacity", vietnamese: "công suất", phonetic: "/kəˈpæsəti/", category: "Manufacturing", example: "We are at full capacity."),
        ToeicWord(english: "output", vietnamese: "sản lượng", phonetic: "/ˈaʊtpʊt/", category: "Manufacturing", example: "Increase output by 20%."),
        ToeicWord(english: "productivity", vietnamese: "năng suất", phonetic: "/ˌproʊdʌkˈtɪvəti/", category: "Manufacturing", example: "Productivity improved this quarter."),
        ToeicWord(english: "raw material", vietnamese: "nguyên liệu thô", phonetic: "/rɔː məˈtɪriəl/", category: "Manufacturing", example: "Raw materials are imported."),
        ToeicWord(english: "streamline", vietnamese: "tinh gọn, hợp lý hóa", phonetic: "/ˈstriːmlaɪn/", category: "Manufacturing", example: "Streamline the production process."),
        ToeicWord(english: "automate", vietnamese: "tự động hóa", phonetic: "/ˈɔːtəmeɪt/", category: "Manufacturing", example: "We plan to automate the line."),
        ToeicWord(english: "efficiency", vietnamese: "hiệu suất", phonetic: "/ɪˈfɪʃnsi/", category: "Manufacturing", example: "Improve manufacturing efficiency."),
    ]

    // MARK: - 29. Product Development
    static let productDevelopment: [ToeicWord] = [
        ToeicWord(english: "prototype", vietnamese: "nguyên mẫu", phonetic: "/ˈproʊtətaɪp/", category: "Product Dev", example: "The prototype is ready for testing."),
        ToeicWord(english: "innovation", vietnamese: "đổi mới, sáng tạo", phonetic: "/ˌɪnəˈveɪʃn/", category: "Product Dev", example: "Innovation drives our company."),
        ToeicWord(english: "research", vietnamese: "nghiên cứu", phonetic: "/rɪˈsɜːrtʃ/", category: "Product Dev", example: "Invest in research and development."),
        ToeicWord(english: "patent", vietnamese: "bằng sáng chế", phonetic: "/ˈpætnt/", category: "Product Dev", example: "File a patent for the invention."),
        ToeicWord(english: "enhance", vietnamese: "cải tiến, nâng cao", phonetic: "/ɪnˈhæns/", category: "Product Dev", example: "Enhance the user experience."),
        ToeicWord(english: "modify", vietnamese: "sửa đổi, điều chỉnh", phonetic: "/ˈmɑːdɪfaɪ/", category: "Product Dev", example: "Modify the design based on feedback."),
        ToeicWord(english: "phase", vietnamese: "giai đoạn", phonetic: "/feɪz/", category: "Product Dev", example: "We are in the testing phase."),
        ToeicWord(english: "specification", vietnamese: "thông số kỹ thuật", phonetic: "/ˌspesɪfɪˈkeɪʃn/", category: "Product Dev", example: "Follow the design specifications."),
    ]

    // MARK: - 30. Restaurants & Dining
    static let restaurants: [ToeicWord] = [
        ToeicWord(english: "reservation", vietnamese: "đặt chỗ", phonetic: "/ˌrezərˈveɪʃn/", category: "Restaurants", example: "Make a reservation for two."),
        ToeicWord(english: "appetizer", vietnamese: "món khai vị", phonetic: "/ˈæpɪtaɪzər/", category: "Restaurants", example: "Would you like an appetizer?"),
        ToeicWord(english: "beverage", vietnamese: "đồ uống", phonetic: "/ˈbevərɪdʒ/", category: "Restaurants", example: "What beverage would you like?"),
        ToeicWord(english: "complimentary", vietnamese: "miễn phí (kèm theo)", phonetic: "/ˌkɑːmplɪˈmentəri/", category: "Restaurants", example: "Enjoy a complimentary dessert."),
        ToeicWord(english: "cuisine", vietnamese: "ẩm thực", phonetic: "/kwɪˈziːn/", category: "Restaurants", example: "We serve Italian cuisine."),
        ToeicWord(english: "gratuity", vietnamese: "tiền tip", phonetic: "/ɡrəˈtuːəti/", category: "Restaurants", example: "A 15% gratuity is included."),
        ToeicWord(english: "specialize", vietnamese: "chuyên về", phonetic: "/ˈspeʃəlaɪz/", category: "Restaurants", example: "We specialize in seafood."),
        ToeicWord(english: "portion", vietnamese: "khẩu phần", phonetic: "/ˈpɔːrʃn/", category: "Restaurants", example: "The portions are generous."),
    ]

    // MARK: - 31. Cooking & Food
    static let cooking: [ToeicWord] = [
        ToeicWord(english: "ingredient", vietnamese: "nguyên liệu, thành phần", phonetic: "/ɪnˈɡriːdiənt/", category: "Cooking", example: "Use fresh ingredients only."),
        ToeicWord(english: "recipe", vietnamese: "công thức nấu ăn", phonetic: "/ˈresəpi/", category: "Cooking", example: "Follow the recipe carefully."),
        ToeicWord(english: "nutritious", vietnamese: "bổ dưỡng", phonetic: "/nuːˈtrɪʃəs/", category: "Cooking", example: "This meal is very nutritious."),
        ToeicWord(english: "seasoning", vietnamese: "gia vị", phonetic: "/ˈsiːzənɪŋ/", category: "Cooking", example: "Add seasoning to taste."),
        ToeicWord(english: "organic", vietnamese: "hữu cơ", phonetic: "/ɔːrˈɡænɪk/", category: "Cooking", example: "We use organic vegetables."),
        ToeicWord(english: "preserve", vietnamese: "bảo quản", phonetic: "/prɪˈzɜːrv/", category: "Cooking", example: "Preserve food in the refrigerator."),
    ]

    // MARK: - 32. Events & Entertainment
    static let events: [ToeicWord] = [
        ToeicWord(english: "celebrate", vietnamese: "kỷ niệm, ăn mừng", phonetic: "/ˈselɪbreɪt/", category: "Events", example: "We celebrate our anniversary."),
        ToeicWord(english: "coordinate", vietnamese: "phối hợp", phonetic: "/koʊˈɔːrdɪneɪt/", category: "Events", example: "Coordinate the event logistics."),
        ToeicWord(english: "entertainment", vietnamese: "giải trí", phonetic: "/ˌentərˈteɪnmənt/", category: "Events", example: "Live entertainment is provided."),
        ToeicWord(english: "occasion", vietnamese: "dịp, sự kiện", phonetic: "/əˈkeɪʒn/", category: "Events", example: "A special occasion calls for cake."),
        ToeicWord(english: "organize", vietnamese: "tổ chức", phonetic: "/ˈɔːrɡənaɪz/", category: "Events", example: "We organize annual conferences."),
        ToeicWord(english: "venue", vietnamese: "địa điểm tổ chức", phonetic: "/ˈvenjuː/", category: "Events", example: "The venue holds 500 people."),
        ToeicWord(english: "sponsor", vietnamese: "nhà tài trợ, tài trợ", phonetic: "/ˈspɑːnsər/", category: "Events", example: "The event is sponsored by ABC Corp."),
        ToeicWord(english: "invitation", vietnamese: "lời mời", phonetic: "/ˌɪnvɪˈteɪʃn/", category: "Events", example: "Send out the invitations."),
    ]

    // MARK: - 33. Travel
    static let travel: [ToeicWord] = [
        ToeicWord(english: "itinerary", vietnamese: "lịch trình", phonetic: "/aɪˈtɪnəreri/", category: "Travel", example: "Check your travel itinerary."),
        ToeicWord(english: "destination", vietnamese: "điểm đến", phonetic: "/ˌdestɪˈneɪʃn/", category: "Travel", example: "Our destination is Tokyo."),
        ToeicWord(english: "depart", vietnamese: "khởi hành", phonetic: "/dɪˈpɑːrt/", category: "Travel", example: "The train departs at noon."),
        ToeicWord(english: "luggage", vietnamese: "hành lý", phonetic: "/ˈlʌɡɪdʒ/", category: "Travel", example: "Collect your luggage at carousel 3."),
        ToeicWord(english: "passport", vietnamese: "hộ chiếu", phonetic: "/ˈpæspɔːrt/", category: "Travel", example: "Your passport must be valid."),
        ToeicWord(english: "accommodation", vietnamese: "chỗ ở", phonetic: "/əˌkɑːməˈdeɪʃn/", category: "Travel", example: "Book accommodation in advance."),
        ToeicWord(english: "excursion", vietnamese: "chuyến tham quan", phonetic: "/ɪkˈskɜːrʒn/", category: "Travel", example: "Join the city excursion tour."),
        ToeicWord(english: "round-trip", vietnamese: "khứ hồi", phonetic: "/raʊnd trɪp/", category: "Travel", example: "Book a round-trip ticket."),
    ]

    // MARK: - 34. Airlines
    static let airlines: [ToeicWord] = [
        ToeicWord(english: "boarding", vietnamese: "lên máy bay", phonetic: "/ˈbɔːrdɪŋ/", category: "Airlines", example: "Boarding begins in 20 minutes."),
        ToeicWord(english: "delay", vietnamese: "trì hoãn", phonetic: "/dɪˈleɪ/", category: "Airlines", example: "The flight was delayed 2 hours."),
        ToeicWord(english: "departure", vietnamese: "khởi hành", phonetic: "/dɪˈpɑːrtʃər/", category: "Airlines", example: "Check the departure gate."),
        ToeicWord(english: "domestic", vietnamese: "nội địa", phonetic: "/dəˈmestɪk/", category: "Airlines", example: "Domestic flights are terminal 1."),
        ToeicWord(english: "international", vietnamese: "quốc tế", phonetic: "/ˌɪntərˈnæʃnəl/", category: "Airlines", example: "International flights are terminal 2."),
        ToeicWord(english: "turbulence", vietnamese: "nhiễu động", phonetic: "/ˈtɜːrbjələns/", category: "Airlines", example: "We experienced mild turbulence."),
        ToeicWord(english: "connecting flight", vietnamese: "chuyến bay nối chuyến", phonetic: "/kəˈnektɪŋ flaɪt/", category: "Airlines", example: "Your connecting flight leaves at 3 PM."),
        ToeicWord(english: "overhead compartment", vietnamese: "ngăn hành lý phía trên", phonetic: "/ˌoʊvərˈhed kəmˈpɑːrtmənt/", category: "Airlines", example: "Store bags in the overhead compartment."),
    ]

    // MARK: - 35. Train Stations
    static let trainStations: [ToeicWord] = [
        ToeicWord(english: "commute", vietnamese: "đi lại hàng ngày", phonetic: "/kəˈmjuːt/", category: "Trains", example: "I commute by train daily."),
        ToeicWord(english: "fare", vietnamese: "giá vé", phonetic: "/fer/", category: "Trains", example: "The fare is $5 one way."),
        ToeicWord(english: "platform", vietnamese: "sân ga, nền tảng", phonetic: "/ˈplætfɔːrm/", category: "Trains", example: "The train arrives at platform 3."),
        ToeicWord(english: "schedule", vietnamese: "lịch trình, thời khóa biểu", phonetic: "/ˈskedʒuːl/", category: "Trains", example: "Check the train schedule."),
        ToeicWord(english: "transfer", vietnamese: "chuyển tuyến", phonetic: "/ˈtrænsfɜːr/", category: "Trains", example: "Transfer at the next station."),
        ToeicWord(english: "peak hours", vietnamese: "giờ cao điểm", phonetic: "/piːk aʊərz/", category: "Trains", example: "Avoid traveling during peak hours."),
        ToeicWord(english: "terminal", vietnamese: "nhà ga, trạm cuối", phonetic: "/ˈtɜːrmɪnl/", category: "Trains", example: "Meet me at the terminal."),
        ToeicWord(english: "punctual", vietnamese: "đúng giờ", phonetic: "/ˈpʌŋktʃuəl/", category: "Trains", example: "The train is always punctual."),
    ]

    // MARK: - 36. Hotels
    static let hotels: [ToeicWord] = [
        ToeicWord(english: "amenity", vietnamese: "tiện nghi", phonetic: "/əˈmenəti/", category: "Hotels", example: "The hotel offers many amenities."),
        ToeicWord(english: "check-in", vietnamese: "nhận phòng", phonetic: "/tʃek ɪn/", category: "Hotels", example: "Check-in is at 3 PM."),
        ToeicWord(english: "check-out", vietnamese: "trả phòng", phonetic: "/tʃek aʊt/", category: "Hotels", example: "Check-out is at 11 AM."),
        ToeicWord(english: "concierge", vietnamese: "lễ tân, nhân viên hỗ trợ", phonetic: "/ˌkɑːnsiˈerʒ/", category: "Hotels", example: "Ask the concierge for directions."),
        ToeicWord(english: "suite", vietnamese: "phòng cao cấp", phonetic: "/swiːt/", category: "Hotels", example: "Book the executive suite."),
        ToeicWord(english: "vacancy", vietnamese: "phòng trống", phonetic: "/ˈveɪkənsi/", category: "Hotels", example: "Do you have any vacancies?"),
        ToeicWord(english: "housekeeping", vietnamese: "dọn phòng", phonetic: "/ˈhaʊskiːpɪŋ/", category: "Hotels", example: "Call housekeeping for extra towels."),
        ToeicWord(english: "complimentary", vietnamese: "miễn phí (kèm theo)", phonetic: "/ˌkɑːmplɪˈmentəri/", category: "Hotels", example: "Complimentary breakfast is included."),
    ]

    // MARK: - 37. Car Rentals
    static let carRentals: [ToeicWord] = [
        ToeicWord(english: "collision", vietnamese: "va chạm", phonetic: "/kəˈlɪʒn/", category: "Car Rentals", example: "Get collision insurance."),
        ToeicWord(english: "compact", vietnamese: "nhỏ gọn", phonetic: "/ˈkɑːmpækt/", category: "Car Rentals", example: "Rent a compact car for the city."),
        ToeicWord(english: "insurance", vietnamese: "bảo hiểm", phonetic: "/ɪnˈʃʊrəns/", category: "Car Rentals", example: "Insurance is highly recommended."),
        ToeicWord(english: "mileage", vietnamese: "số km đã đi", phonetic: "/ˈmaɪlɪdʒ/", category: "Car Rentals", example: "There is no mileage limit."),
        ToeicWord(english: "valid", vietnamese: "hợp lệ, có hiệu lực", phonetic: "/ˈvælɪd/", category: "Car Rentals", example: "A valid license is required."),
        ToeicWord(english: "inspection", vietnamese: "kiểm tra", phonetic: "/ɪnˈspekʃn/", category: "Car Rentals", example: "Complete a vehicle inspection first."),
        ToeicWord(english: "fuel", vietnamese: "nhiên liệu", phonetic: "/fjuːəl/", category: "Car Rentals", example: "Return the car with a full tank of fuel."),
        ToeicWord(english: "convertible", vietnamese: "xe mui trần", phonetic: "/kənˈvɜːrtəbl/", category: "Car Rentals", example: "Rent a convertible for the coast."),
    ]

    // MARK: - 38. Movies & Theater
    static let movies: [ToeicWord] = [
        ToeicWord(english: "admission", vietnamese: "vé vào cửa", phonetic: "/ədˈmɪʃn/", category: "Movies", example: "Admission is $12 per person."),
        ToeicWord(english: "audience", vietnamese: "khán giả", phonetic: "/ˈɔːdiəns/", category: "Movies", example: "The audience applauded loudly."),
        ToeicWord(english: "critic", vietnamese: "nhà phê bình", phonetic: "/ˈkrɪtɪk/", category: "Movies", example: "Critics gave it 4 stars."),
        ToeicWord(english: "premiere", vietnamese: "buổi ra mắt", phonetic: "/prɪˈmɪr/", category: "Movies", example: "Attend the movie premiere."),
        ToeicWord(english: "screening", vietnamese: "buổi chiếu phim", phonetic: "/ˈskriːnɪŋ/", category: "Movies", example: "The screening starts at 7 PM."),
        ToeicWord(english: "subtitle", vietnamese: "phụ đề", phonetic: "/ˈsʌbtaɪtl/", category: "Movies", example: "The film has English subtitles."),
    ]

    // MARK: - 39. Theater
    static let theater: [ToeicWord] = [
        ToeicWord(english: "applause", vietnamese: "tràng pháo tay", phonetic: "/əˈplɔːz/", category: "Theater", example: "The applause lasted five minutes."),
        ToeicWord(english: "costume", vietnamese: "trang phục", phonetic: "/ˈkɑːstuːm/", category: "Theater", example: "The costumes were elaborate."),
        ToeicWord(english: "intermission", vietnamese: "giờ nghỉ giải lao", phonetic: "/ˌɪntərˈmɪʃn/", category: "Theater", example: "Intermission is 15 minutes."),
        ToeicWord(english: "performance", vietnamese: "buổi biểu diễn", phonetic: "/pərˈfɔːrməns/", category: "Theater", example: "The performance was outstanding."),
        ToeicWord(english: "rehearsal", vietnamese: "buổi tập dượt", phonetic: "/rɪˈhɜːrsl/", category: "Theater", example: "Rehearsal is at 2 PM today."),
        ToeicWord(english: "stage", vietnamese: "sân khấu", phonetic: "/steɪdʒ/", category: "Theater", example: "The actors are on stage."),
    ]

    // MARK: - 40. Music
    static let music: [ToeicWord] = [
        ToeicWord(english: "choir", vietnamese: "dàn hợp xướng", phonetic: "/kwaɪər/", category: "Music", example: "The choir performed beautifully."),
        ToeicWord(english: "compose", vietnamese: "sáng tác", phonetic: "/kəmˈpoʊz/", category: "Music", example: "She composed the soundtrack."),
        ToeicWord(english: "concert", vietnamese: "buổi hòa nhạc", phonetic: "/ˈkɑːnsərt/", category: "Music", example: "The concert sold out quickly."),
        ToeicWord(english: "instrument", vietnamese: "nhạc cụ", phonetic: "/ˈɪnstrəmənt/", category: "Music", example: "She plays several instruments."),
        ToeicWord(english: "orchestra", vietnamese: "dàn nhạc giao hưởng", phonetic: "/ˈɔːrkɪstrə/", category: "Music", example: "The orchestra played Mozart."),
        ToeicWord(english: "rhythm", vietnamese: "nhịp điệu", phonetic: "/ˈrɪðəm/", category: "Music", example: "The rhythm is catchy."),
    ]

    // MARK: - 41. Media & News
    static let media: [ToeicWord] = [
        ToeicWord(english: "article", vietnamese: "bài báo", phonetic: "/ˈɑːrtɪkl/", category: "Media", example: "Read the article online."),
        ToeicWord(english: "broadcast", vietnamese: "phát sóng", phonetic: "/ˈbrɔːdkæst/", category: "Media", example: "The news is broadcast at 6 PM."),
        ToeicWord(english: "editorial", vietnamese: "bài xã luận", phonetic: "/ˌedɪˈtɔːriəl/", category: "Media", example: "The editorial was controversial."),
        ToeicWord(english: "headline", vietnamese: "tiêu đề", phonetic: "/ˈhedlaɪn/", category: "Media", example: "The headline caught my attention."),
        ToeicWord(english: "subscribe", vietnamese: "đăng ký (nhận tin)", phonetic: "/səbˈskraɪb/", category: "Media", example: "Subscribe to our newsletter."),
        ToeicWord(english: "publish", vietnamese: "xuất bản, đăng tải", phonetic: "/ˈpʌblɪʃ/", category: "Media", example: "The report was published today."),
        ToeicWord(english: "coverage", vietnamese: "phạm vi đưa tin", phonetic: "/ˈkʌvərɪdʒ/", category: "Media", example: "Media coverage was extensive."),
        ToeicWord(english: "journalism", vietnamese: "báo chí", phonetic: "/ˈdʒɜːrnəlɪzəm/", category: "Media", example: "She studied journalism in college."),
    ]

    // MARK: - 42. Doctor Visits
    static let doctor: [ToeicWord] = [
        ToeicWord(english: "appointment", vietnamese: "cuộc hẹn", phonetic: "/əˈpɔɪntmənt/", category: "Doctor", example: "Schedule an appointment."),
        ToeicWord(english: "diagnose", vietnamese: "chẩn đoán", phonetic: "/ˈdaɪəɡnoʊz/", category: "Doctor", example: "The doctor diagnosed the illness."),
        ToeicWord(english: "examination", vietnamese: "khám, kiểm tra", phonetic: "/ɪɡˌzæmɪˈneɪʃn/", category: "Doctor", example: "A thorough examination is needed."),
        ToeicWord(english: "prescription", vietnamese: "đơn thuốc", phonetic: "/prɪˈskrɪpʃn/", category: "Doctor", example: "Get the prescription filled."),
        ToeicWord(english: "symptom", vietnamese: "triệu chứng", phonetic: "/ˈsɪmptəm/", category: "Doctor", example: "Describe your symptoms."),
        ToeicWord(english: "treatment", vietnamese: "điều trị", phonetic: "/ˈtriːtmənt/", category: "Doctor", example: "The treatment was effective."),
        ToeicWord(english: "physical", vietnamese: "khám sức khỏe tổng quát", phonetic: "/ˈfɪzɪkl/", category: "Doctor", example: "Get an annual physical."),
        ToeicWord(english: "specialist", vietnamese: "bác sĩ chuyên khoa", phonetic: "/ˈspeʃəlɪst/", category: "Doctor", example: "See a specialist for this issue."),
    ]

    // MARK: - 43. Dentist
    static let dentist: [ToeicWord] = [
        ToeicWord(english: "cavity", vietnamese: "sâu răng", phonetic: "/ˈkævəti/", category: "Dentist", example: "You have a small cavity."),
        ToeicWord(english: "filling", vietnamese: "trám răng", phonetic: "/ˈfɪlɪŋ/", category: "Dentist", example: "You need a filling replaced."),
        ToeicWord(english: "hygiene", vietnamese: "vệ sinh", phonetic: "/ˈhaɪdʒiːn/", category: "Dentist", example: "Practice good dental hygiene."),
        ToeicWord(english: "extraction", vietnamese: "nhổ răng", phonetic: "/ɪkˈstrækʃn/", category: "Dentist", example: "A tooth extraction may be needed."),
        ToeicWord(english: "orthodontist", vietnamese: "bác sĩ chỉnh nha", phonetic: "/ˌɔːrθəˈdɑːntɪst/", category: "Dentist", example: "See an orthodontist for braces."),
        ToeicWord(english: "checkup", vietnamese: "khám định kỳ", phonetic: "/ˈtʃekʌp/", category: "Dentist", example: "Schedule a dental checkup."),
    ]

    // MARK: - 44. Health & Fitness
    static let health: [ToeicWord] = [
        ToeicWord(english: "allergy", vietnamese: "dị ứng", phonetic: "/ˈælərdʒi/", category: "Health", example: "Do you have any allergies?"),
        ToeicWord(english: "diet", vietnamese: "chế độ ăn", phonetic: "/ˈdaɪət/", category: "Health", example: "Maintain a balanced diet."),
        ToeicWord(english: "exercise", vietnamese: "tập thể dục", phonetic: "/ˈeksərsaɪz/", category: "Health", example: "Exercise regularly for health."),
        ToeicWord(english: "recovery", vietnamese: "sự hồi phục", phonetic: "/rɪˈkʌvəri/", category: "Health", example: "A full recovery is expected."),
        ToeicWord(english: "supplement", vietnamese: "thực phẩm bổ sung", phonetic: "/ˈsʌplɪmənt/", category: "Health", example: "Take vitamin supplements daily."),
        ToeicWord(english: "wellness", vietnamese: "sức khỏe, sự khỏe mạnh", phonetic: "/ˈwelnəs/", category: "Health", example: "The company promotes wellness."),
        ToeicWord(english: "chronic", vietnamese: "mãn tính", phonetic: "/ˈkrɑːnɪk/", category: "Health", example: "He suffers from chronic pain."),
        ToeicWord(english: "immune", vietnamese: "miễn dịch", phonetic: "/ɪˈmjuːn/", category: "Health", example: "Boost your immune system."),
    ]

    // MARK: - 45. Hospitals
    static let hospitals: [ToeicWord] = [
        ToeicWord(english: "admission", vietnamese: "nhập viện", phonetic: "/ədˈmɪʃn/", category: "Hospitals", example: "Hospital admission was required."),
        ToeicWord(english: "discharge", vietnamese: "xuất viện", phonetic: "/dɪsˈtʃɑːrdʒ/", category: "Hospitals", example: "She was discharged yesterday."),
        ToeicWord(english: "emergency", vietnamese: "cấp cứu, khẩn cấp", phonetic: "/ɪˈmɜːrdʒənsi/", category: "Hospitals", example: "Go to the emergency room."),
        ToeicWord(english: "intensive care", vietnamese: "chăm sóc đặc biệt", phonetic: "/ɪnˈtensɪv ker/", category: "Hospitals", example: "The patient is in intensive care."),
        ToeicWord(english: "operation", vietnamese: "ca phẫu thuật", phonetic: "/ˌɑːpəˈreɪʃn/", category: "Hospitals", example: "The operation was successful."),
        ToeicWord(english: "ward", vietnamese: "khu, khoa (bệnh viện)", phonetic: "/wɔːrd/", category: "Hospitals", example: "She is in the maternity ward."),
        ToeicWord(english: "outpatient", vietnamese: "bệnh nhân ngoại trú", phonetic: "/ˈaʊtpeɪʃnt/", category: "Hospitals", example: "Outpatient services are available."),
        ToeicWord(english: "surgeon", vietnamese: "bác sĩ phẫu thuật", phonetic: "/ˈsɜːrdʒən/", category: "Hospitals", example: "The surgeon is very experienced."),
    ]

    // MARK: - Category list
    static var allCategories: [String] {
        let cats = allWords.map { $0.category }
        return Array(Set(cats)).sorted()
    }
}
