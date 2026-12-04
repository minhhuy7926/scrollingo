import Foundation

/// Ngân hàng câu ví dụ ngoại tuyến mở rộng cho từ đa nghĩa, từ vựng mẫu và các cụm ForumFlash trọng điểm (Phase 3 / V55.0 §7 & §20).
/// Mọi câu đều tự nhiên, >= 6 từ, chỉ chứa đúng 1 lần xuất hiện của từ/cụm mục tiêu để tạo Cloze đơn trị 100%,
/// kèm bản dịch tiếng Việt tự nhiên và ngữ cảnh đa chủ đề.
public enum ExtendedExampleBank {
    public static func examples(
        forWord rawWord: String,
        partOfSpeech rawPOS: String,
        meaning rawMeaning: String = ""
    ) -> [CuratedExampleBank.Entry] {
        let term = rawWord.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let posLow = rawPOS.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let meaningLow = rawMeaning.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()

        if term == "bank" {
            if meaningLow.contains("sông") || meaningLow.contains("bờ") {
                return entriesByKey["bank|river"] ?? []
            }
            return entriesByKey["bank|money"] ?? []
        }

        if term == "book" {
            if posLow.contains("verb") || posLow.contains("động từ") || meaningLow.contains("đặt") {
                return entriesByKey["book|verb"] ?? []
            }
            return entriesByKey["book|noun"] ?? []
        }

        if term == "appointment" {
            if meaningLow.contains("bổ nhiệm") || meaningLow.contains("chức vụ") {
                return entriesByKey["appointment|role"] ?? []
            }
            return entriesByKey["appointment|meeting"] ?? []
        }

        if term == "design" {
            if posLow.contains("noun") || posLow.contains("danh từ") || meaningLow.contains("bản thiết kế") || meaningLow.contains("kiểu dáng") {
                return entriesByKey["design|noun"] ?? []
            }
            return entriesByKey["design|verb"] ?? []
        }

        if term == "bill" {
            if meaningLow.contains("luật") {
                return entriesByKey["bill|law"] ?? []
            }
            return entriesByKey["bill|payment"] ?? []
        }

        if term == "share" {
            if posLow.contains("noun") || posLow.contains("danh từ") || meaningLow.contains("cổ phần") || meaningLow.contains("phần chia") {
                return entriesByKey["share|noun"] ?? []
            }
            return entriesByKey["share|verb"] ?? []
        }

        if term == "address" {
            if posLow.contains("verb") || posLow.contains("động từ") || meaningLow.contains("giải quyết") {
                return entriesByKey["address|verb"] ?? []
            }
            return entriesByKey["address|noun"] ?? []
        }

        if term == "yield" {
            if posLow.contains("noun") || posLow.contains("danh từ") || meaningLow.contains("sản lượng") || meaningLow.contains("lợi suất") {
                return entriesByKey["yield|noun"] ?? []
            }
            return entriesByKey["yield|verb"] ?? []
        }

        if term == "shift" {
            if posLow.contains("verb") || posLow.contains("động từ") || meaningLow.contains("chuyển") || meaningLow.contains("thay đổi") {
                return entriesByKey["shift|verb"] ?? []
            }
            return entriesByKey["shift|noun"] ?? []
        }

        return entriesByKey[term] ?? []
    }

    public static let entriesByKey: [String: [CuratedExampleBank.Entry]] = [
        // MARK: - Multi-Sense Disambiguated Entries
        "bank|money": [
            CuratedExampleBank.Entry(sentence: "The central bank lowered interest rates to encourage small business lending.", translation: "Ngân hàng trung ương đã hạ lãi suất để khuyến khích cho doanh nghiệp nhỏ vay vốn.", topic: "Economy", difficulty: 2),
            CuratedExampleBank.Entry(sentence: "Remember to notify your bank before using your debit card overseas.", translation: "Hãy nhớ thông báo cho ngân hàng trước khi dùng thẻ ghi nợ ở nước ngoài.", topic: "Travel", difficulty: 1),
            CuratedExampleBank.Entry(sentence: "An online bank often waives monthly maintenance fees for digital accounts.", translation: "Ngân hàng trực tuyến thường miễn phí duy trì hằng tháng cho tài khoản số.", topic: "Finance", difficulty: 2),
            CuratedExampleBank.Entry(sentence: "Our local bank extended Friday opening hours for working commuters.", translation: "Ngân hàng địa phương của chúng tôi đã kéo dài giờ mở cửa thứ Sáu cho người đi làm.", topic: "Daily Life", difficulty: 1)
        ],
        "bank|river": [
            CuratedExampleBank.Entry(sentence: "Volunteers planted native reeds along the steep bank to stop soil erosion.", translation: "Tình nguyện viên trồng lau sậy bản địa dọc bờ sông dốc để chống xói mòn đất.", topic: "Environment", difficulty: 2),
            CuratedExampleBank.Entry(sentence: "Early fishermen cast their nets from the quiet muddy bank at dawn.", translation: "Những người đánh cá dậy sớm quăng lưới từ bờ bùn yên tĩnh lúc rạng đông.", topic: "Daily Life", difficulty: 2)
        ],
        "book|noun": [
            CuratedExampleBank.Entry(sentence: "This illustrated reference book explains economic terms through simple everyday stories.", translation: "Cuốn sách tham khảo có tranh minh họa này giải thích thuật ngữ kinh tế qua chuyện đời thường.", topic: "Education", difficulty: 2),
            CuratedExampleBank.Entry(sentence: "Every passenger on the sleeper train brought a thick novel or travel book.", translation: "Mỗi hành khách trên chuyến tàu đêm đều mang theo tiểu thuyết dày hoặc sách du lịch.", topic: "Travel", difficulty: 2)
        ],
        "book|verb": [
            CuratedExampleBank.Entry(sentence: "Tourists usually book guided museum passes online weeks before peak season.", translation: "Du khách thường đặt trước vé tham quan bảo tàng trực tuyến nhiều tuần trước mùa cao điểm.", topic: "Tourism", difficulty: 2),
            CuratedExampleBank.Entry(sentence: "Please book the conference room early if your team needs projector equipment.", translation: "Vui lòng đặt trước phòng họp sớm nếu nhóm bạn cần dùng máy chiếu.", topic: "Work", difficulty: 2)
        ],
        "appointment|meeting": [
            CuratedExampleBank.Entry(sentence: "Please arrive ten minutes before your morning appointment with the family doctor.", translation: "Vui lòng đến trước giờ hẹn buổi sáng với bác sĩ gia đình mười phút.", topic: "Health", difficulty: 1),
            CuratedExampleBank.Entry(sentence: "I rescheduled my visa appointment to next Thursday due to heavy rain.", translation: "Tôi đã dời lịch hẹn thị thực sang thứ Năm tuần tới vì mưa lớn.", topic: "Travel", difficulty: 2),
            CuratedExampleBank.Entry(sentence: "Our advisor prefers confirming every client appointment by calendar invite.", translation: "Cố vấn của chúng tôi thích xác nhận mọi cuộc hẹn khách hàng qua thư mời lịch.", topic: "Work", difficulty: 2),
            CuratedExampleBank.Entry(sentence: "Missing a clinic appointment without notice may delay follow-up care.", translation: "Bỏ lỡ cuộc hẹn phòng khám mà không báo trước có thể làm chậm việc theo dõi điều trị.", topic: "Health", difficulty: 2)
        ],
        "appointment|role": [
            CuratedExampleBank.Entry(sentence: "Staff welcomed the appointment of an experienced engineer to lead safety audits.", translation: "Nhân viên hoan nghênh việc bổ nhiệm một kỹ sư giàu kinh nghiệm phụ trách kiểm tra an toàn.", topic: "Work", difficulty: 3),
            CuratedExampleBank.Entry(sentence: "His formal appointment as museum curator followed ten years of preservation research.", translation: "Quyết định bổ nhiệm chính thức ông làm giám tuyển bảo tàng nối tiếp mười năm nghiên cứu bảo tồn.", topic: "Culture", difficulty: 3),
            CuratedExampleBank.Entry(sentence: "Board members voted unanimously to approve her appointment as regional director.", translation: "Các thành viên hội đồng đã bỏ phiếu nhất trí phê chuẩn việc bổ nhiệm bà làm giám đốc khu vực.", topic: "Government", difficulty: 3),
            CuratedExampleBank.Entry(sentence: "A transparent appointment process builds public confidence in municipal agencies.", translation: "Quy trình bổ nhiệm minh bạch giúp xây dựng niềm tin công chúng vào các cơ quan đô thị.", topic: "Government", difficulty: 3)
        ],
        "design|noun": [
            CuratedExampleBank.Entry(sentence: "The modular design lets mechanics swap worn battery packs in minutes.", translation: "Thiết kế dạng mô-đun cho phép thợ máy thay cụm pin mòn chỉ trong vài phút.", topic: "Technology", difficulty: 2),
            CuratedExampleBank.Entry(sentence: "Judges praised the curved timber design of the coastal library roof.", translation: "Ban giám khảo khen ngợi thiết kế mái gỗ uốn cong của thư viện ven biển.", topic: "Architecture", difficulty: 2),
            CuratedExampleBank.Entry(sentence: "Clean visual design reduces eye strain during evening study sessions.", translation: "Thiết kế trực quan gọn gàng giúp giảm mỏi mắt trong các buổi học tối.", topic: "Daily Life", difficulty: 2),
            CuratedExampleBank.Entry(sentence: "Simple packaging design lowered shipping weight across international orders.", translation: "Thiết kế bao bì tối giản đã giảm trọng lượng vận chuyển cho các đơn hàng quốc tế.", topic: "Economy", difficulty: 2)
        ],
        "design|verb": [
            CuratedExampleBank.Entry(sentence: "Coastal towns design elevated walkways to stay dry during king tides.", translation: "Các thị trấn ven biển thiết kế lối đi bộ trên cao để luôn khô ráo khi triều cường.", topic: "Cities", difficulty: 2),
            CuratedExampleBank.Entry(sentence: "Instructors design short diagnostic quizzes to spot grammar gaps early.", translation: "Giảng viên thiết kế bài kiểm tra chẩn đoán ngắn để sớm phát hiện lỗ hổng ngữ pháp.", topic: "Education", difficulty: 2)
        ],
        "bill|payment": [
            CuratedExampleBank.Entry(sentence: "Splitting the restaurant bill equally saved our large group several minutes.", translation: "Chia đều hóa đơn nhà hàng giúp nhóm đông của chúng tôi tiết kiệm khá nhiều thời gian.", topic: "Daily Life", difficulty: 1),
            CuratedExampleBank.Entry(sentence: "Insulating attic windows cut our winter heating bill by nearly a third.", translation: "Cách nhiệt cửa sổ gác mái đã giảm gần một phần ba hóa đơn sưởi ấm mùa đông.", topic: "Housing", difficulty: 2),
            CuratedExampleBank.Entry(sentence: "Customers can download an itemized utility bill from the municipal portal.", translation: "Khách hàng có thể tải xuống hóa đơn điện nước chi tiết từ cổng thông tin thành phố.", topic: "Finance", difficulty: 2),
            CuratedExampleBank.Entry(sentence: "Automatic payments ensure you never forget a monthly internet bill.", translation: "Thanh toán tự động bảo đảm bạn không bao giờ quên hóa đơn internet hằng tháng.", topic: "Technology", difficulty: 1)
        ],
        "bill|law": [
            CuratedExampleBank.Entry(sentence: "Senators amended the agricultural subsidy bill before calling the final vote.", translation: "Các thượng nghị sĩ đã chỉnh sửa dự luật trợ cấp nông nghiệp trước khi bỏ phiếu cuối.", topic: "Government", difficulty: 3),
            CuratedExampleBank.Entry(sentence: "Consumer advocates urged parliament to pass the digital privacy bill quickly.", translation: "Các nhà bảo vệ người tiêu dùng kêu gọi quốc hội sớm thông qua dự luật quyền riêng tư số.", topic: "Technology", difficulty: 3)
        ],
        "share|verb": [
            CuratedExampleBank.Entry(sentence: "Graduates often share spacious suburban houses to keep monthly rent manageable.", translation: "Sinh viên mới tốt nghiệp thường thuê chung nhà ngoại ô rộng rãi để giữ tiền nhà hợp lý.", topic: "Housing", difficulty: 2),
            CuratedExampleBank.Entry(sentence: "Clinics now share digital scan results securely with specialist hospitals.", translation: "Các phòng khám hiện chia sẻ kết quả chụp chiếu số một cách an toàn với bệnh viện tuyến chuyên khoa.", topic: "Health", difficulty: 2)
        ],
        "share|noun": [
            CuratedExampleBank.Entry(sentence: "Solar farms now generate a growing share of regional daytime electricity.", translation: "Các trang trại điện mặt trời hiện tạo ra tỷ trọng ngày càng tăng trong sản lượng điện ban ngày.", topic: "Energy", difficulty: 2),
            CuratedExampleBank.Entry(sentence: "Each co-founder received an equal share of voting rights in the studio.", translation: "Mỗi đồng sáng lập nhận được phần quyền biểu quyết ngang nhau trong xưởng thiết kế.", topic: "Economy", difficulty: 2),
            CuratedExampleBank.Entry(sentence: "Public transit captured a larger share of downtown trips after tram expansion.", translation: "Giao thông công cộng chiếm thị phần lớn hơn trong các chuyến đi trung tâm sau khi mở rộng tàu điện.", topic: "Transport", difficulty: 2),
            CuratedExampleBank.Entry(sentence: "Online retail increased its market share steadily among rural households.", translation: "Bán lẻ trực tuyến tăng đều thị phần trong các hộ gia đình nông thôn.", topic: "Economy", difficulty: 2)
        ],
        "address|noun": [
            CuratedExampleBank.Entry(sentence: "Double-check your postal address before confirming the textbook delivery.", translation: "Hãy kiểm tra kỹ địa chỉ bưu điện trước khi xác nhận đơn giao giáo trình.", topic: "Daily Life", difficulty: 1),
            CuratedExampleBank.Entry(sentence: "Tenants must update their billing address with the local council after moving.", translation: "Người thuê nhà phải cập nhật địa chỉ thanh toán với hội đồng địa phương sau khi chuyển chỗ ở.", topic: "Housing", difficulty: 2),
            CuratedExampleBank.Entry(sentence: "Every parcel displays the return address in small print on the label.", translation: "Mỗi bưu kiện đều in địa chỉ người gửi bằng chữ nhỏ trên nhãn dán.", topic: "Work", difficulty: 2),
            CuratedExampleBank.Entry(sentence: "Never type your home address into an unverified public contest form.", translation: "Đừng bao giờ nhập địa chỉ nhà riêng vào biểu mẫu trúng thưởng công khai chưa xác thực.", topic: "Technology", difficulty: 2)
        ],
        "address|verb": [
            CuratedExampleBank.Entry(sentence: "Mayors must address affordable housing shortages before suburban sprawl worsens.", translation: "Các thị trưởng cần giải quyết tình trạng thiếu nhà ở giá phải chăng trước khi đô thị lan rộng hơn.", topic: "Cities", difficulty: 2),
            CuratedExampleBank.Entry(sentence: "Hospitals hired extra counselors to address workplace burnout among night nurses.", translation: "Các bệnh viện tuyển thêm chuyên viên tư vấn để giải quyết kiệt sức nghề nghiệp ở điều dưỡng ca đêm.", topic: "Health", difficulty: 2),
            CuratedExampleBank.Entry(sentence: "Clear diagrams help textbooks address common grammar traps directly.", translation: "Sơ đồ rõ ràng giúp sách giáo khoa xử lý trực tiếp các bẫy ngữ pháp thường gặp.", topic: "Education", difficulty: 2),
            CuratedExampleBank.Entry(sentence: "International treaties aim to address plastic waste flowing into coastal waters.", translation: "Các hiệp ước quốc tế hướng tới giải quyết rác thải nhựa trôi ra vùng biển ven bờ.", topic: "Environment", difficulty: 2)
        ],
        "yield|verb": [
            CuratedExampleBank.Entry(sentence: "Long-term soil restoration can yield healthier grain harvests without extra chemicals.", translation: "Phục hồi đất dài hạn có thể mang lại vụ mùa ngũ cốc khỏe mạnh hơn mà không cần thêm hóa chất.", topic: "Agriculture", difficulty: 3),
            CuratedExampleBank.Entry(sentence: "Careful cross-examination failed to yield concrete evidence for the defense.", translation: "Quá trình thẩm vấn kỹ lưỡng không mang lại bằng chứng cụ thể nào cho bên bào chữa.", topic: "Crime", difficulty: 3),
            CuratedExampleBank.Entry(sentence: "Turning cyclists must always yield to pedestrians crossing at green signals.", translation: "Người đi xe đạp rẽ hướng luôn phải nhường đường cho người đi bộ qua ngã tư đèn xanh.", topic: "Transport", difficulty: 2),
            CuratedExampleBank.Entry(sentence: "Pilot tutoring programs often yield measurable gains in early reading fluency.", translation: "Các chương trình phụ đạo thí điểm thường mang lại cải thiện đo lường được về độ trôi chảy khi đọc sớm.", topic: "Education", difficulty: 3)
        ],
        "yield|noun": [
            CuratedExampleBank.Entry(sentence: "Drip irrigation raised average tomato yield per hectare despite dry summer winds.", translation: "Tưới nhỏ giọt giúp tăng sản lượng cà chua trung bình mỗi héc-ta dù gió hè khô hạn.", topic: "Agriculture", difficulty: 3),
            CuratedExampleBank.Entry(sentence: "Bond investors compared the annual yield against projected inflation.", translation: "Nhà đầu tư trái phiếu so sánh lợi suất hằng năm với mức lạm phát dự báo.", topic: "Economy", difficulty: 3),
            CuratedExampleBank.Entry(sentence: "Cold spring frost cut the orchard apple yield across northern valleys.", translation: "Sương giá đầu xuân làm sụt giảm sản lượng táo tại các thung lũng phía bắc.", topic: "Food", difficulty: 2),
            CuratedExampleBank.Entry(sentence: "Higher energy yield from offshore turbines lowered regional wholesale electricity costs.", translation: "Sản lượng điện cao hơn từ tua-bin ngoài khơi đã kéo giảm giá điện bán buôn khu vực.", topic: "Energy", difficulty: 3)
        ],
        "shift|noun": [
            CuratedExampleBank.Entry(sentence: "Paramedics completed a twelve-hour night shift before handing over patient logs.", translation: "Nhân viên cấp cứu hoàn tất ca trực đêm mười hai tiếng trước khi bàn giao sổ bệnh nhân.", topic: "Health", difficulty: 2),
            CuratedExampleBank.Entry(sentence: "Economists observed a gradual shift from cash payments toward mobile wallets.", translation: "Các nhà kinh tế ghi nhận sự chuyển dịch dần từ thanh toán tiền mặt sang ví di động.", topic: "Economy", difficulty: 2),
            CuratedExampleBank.Entry(sentence: "Working the early morning shift leaves afternoons free for language classes.", translation: "Làm ca sáng sớm giúp buổi chiều rảnh rỗi cho các lớp học ngoại ngữ.", topic: "Work", difficulty: 2),
            CuratedExampleBank.Entry(sentence: "A cultural shift toward cycling encouraged councils to widen downtown lanes.", translation: "Sự chuyển dịch thói quen sang đi xe đạp khuyến khích hội đồng thành phố mở rộng làn đường trung tâm.", topic: "Transport", difficulty: 2)
        ],
        "shift|verb": [
            CuratedExampleBank.Entry(sentence: "Retailers quickly shift seasonal inventory online whenever winter storms arrive.", translation: "Các nhà bán lẻ nhanh chóng chuyển hàng tồn theo mùa lên mạng mỗi khi bão tuyết tới.", topic: "Work", difficulty: 2),
            CuratedExampleBank.Entry(sentence: "Subsidies helped rural commuters shift away from ageing diesel scooters.", translation: "Chính sách trợ giá giúp người đi làm vùng quê chuyển khỏi xe máy dầu cũ kỹ.", topic: "Environment", difficulty: 2),
            CuratedExampleBank.Entry(sentence: "Public debate can shift policy priorities before annual budget talks begin.", translation: "Tranh luận công khai có thể làm thay đổi thứ tự ưu tiên chính sách trước phiên họp ngân sách.", topic: "Government", difficulty: 3),
            CuratedExampleBank.Entry(sentence: "New reading tools shift learner focus from passive recognition to active recall.", translation: "Công cụ học mới chuyển trọng tâm người học từ nhận diện thụ động sang tự nhớ chủ động.", topic: "Education", difficulty: 2)
        ],

        // MARK: - Core & IELTS / ForumFlash Expanded Contextual Sentences
        "mitigate": [
            CuratedExampleBank.Entry(sentence: "Urban trees help mitigate summer heat islands across dense concrete neighbourhoods.", translation: "Cây xanh đô thị giúp giảm nhẹ hiệu ứng đảo nhiệt mùa hè tại các khu dân cư bê tông dày đặc.", topic: "Environment", difficulty: 2),
            CuratedExampleBank.Entry(sentence: "Diversified savings plans mitigate household vulnerability during sudden income drops.", translation: "Kế hoạch tiết kiệm đa dạng giúp giảm thiểu rủi ro tài chính gia đình khi thu nhập sụt giảm đột ngột.", topic: "Economy", difficulty: 3),
            CuratedExampleBank.Entry(sentence: "Permeable pavements mitigate flash flooding after intense tropical downpours.", translation: "Mặt đường thấm nước giúp giảm bớt ngập úng cục bộ sau các cơn mưa nhiệt đới lớn.", topic: "Cities", difficulty: 3),
            CuratedExampleBank.Entry(sentence: "Regular micro-breaks mitigate eye fatigue for engineers working long screen hours.", translation: "Những khoảng nghỉ ngắn đều đặn giúp giảm mỏi mắt cho kỹ sư làm việc nhiều giờ trước màn hình.", topic: "Health", difficulty: 2)
        ],
        "urbanisation": [
            CuratedExampleBank.Entry(sentence: "Rapid urbanisation creates urgent demand for reliable commuter rail corridors.", translation: "Quá trình đô thị hóa nhanh tạo nhu cầu cấp thiết về các tuyến đường sắt đi làm đáng tin cậy.", topic: "Cities", difficulty: 2),
            CuratedExampleBank.Entry(sentence: "Unplanned urbanisation often shrinks wetland buffers near expanding coastal cities.", translation: "Đô thị hóa thiếu quy hoạch thường thu hẹp vùng đệm đất ngập nước quanh các thành phố ven biển.", topic: "Environment", difficulty: 3),
            CuratedExampleBank.Entry(sentence: "Historians trace how industrial urbanisation reshaped traditional village crafts.", translation: "Các nhà sử học lần theo cách đô thị hóa công nghiệp làm biến đổi nghề thủ công truyền thống.", topic: "Culture", difficulty: 3),
            CuratedExampleBank.Entry(sentence: "Balanced urbanisation brings clinics and schools closer to growing suburban populations.", translation: "Đô thị hóa cân bằng đưa phòng khám và trường học đến gần hơn với cư dân ngoại ô đang tăng.", topic: "Housing", difficulty: 2)
        ],
        "urban sprawl": [
            CuratedExampleBank.Entry(sentence: "Strict greenbelt zoning helped the region contain unchecked urban sprawl.", translation: "Quy hoạch vành đai xanh nghiêm ngặt giúp khu vực kiềm chế tình trạng đô thị lan rộng thiếu kiểm soát.", topic: "Cities", difficulty: 3),
            CuratedExampleBank.Entry(sentence: "Long car commutes are a costly side effect of low-density urban sprawl.", translation: "Quãng đường lái xe đi làm dài là hệ quả tốn kém của đô thị hóa dàn trải mật độ thấp.", topic: "Transport", difficulty: 3),
            CuratedExampleBank.Entry(sentence: "Converting brownfield warehouses reduces urban sprawl onto fertile farmland.", translation: "Chuyển đổi nhà kho bỏ hoang giúp giảm tình trạng đô thị lấn chiếm đất nông nghiệp màu mỡ.", topic: "Environment", difficulty: 3),
            CuratedExampleBank.Entry(sentence: "Municipal planners curb urban sprawl by funding walkable mixed-use districts.", translation: "Nhà quy hoạch đô thị hạn chế dàn trải đô thị bằng cách tài trợ các khu phức hợp dễ đi bộ.", topic: "Housing", difficulty: 3)
        ],
        "megacity": [
            CuratedExampleBank.Entry(sentence: "Coordinating clean water pipelines across a sprawling megacity requires automated sensors.", translation: "Điều phối mạng lưới nước sạch cho một siêu đô thị trải rộng đòi hỏi cảm biến tự động.", topic: "Cities", difficulty: 3),
            CuratedExampleBank.Entry(sentence: "Millions commute daily into the Asian megacity by high-speed metro lines.", translation: "Hàng triệu người di chuyển vào siêu đô thị châu Á mỗi ngày bằng các tuyến tàu điện tốc độ cao.", topic: "Transport", difficulty: 2),
            CuratedExampleBank.Entry(sentence: "Night markets still thrive inside hidden alleys of the crowded megacity.", translation: "Các khu chợ đêm vẫn tấp nập trong những con hẻm nhỏ của siêu đô thị đông đúc.", topic: "Tourism", difficulty: 2),
            CuratedExampleBank.Entry(sentence: "Cooling every concrete tower in a tropical megacity strains summer power grids.", translation: "Làm mát mọi tòa nhà bê tông trong siêu đô thị nhiệt đới gây áp lực lên lưới điện mùa hè.", topic: "Energy", difficulty: 3)
        ],
        "metropolis": [
            CuratedExampleBank.Entry(sentence: "Streetcars connected residential suburbs with the bustling commercial metropolis in 1920.", translation: "Xe điện mặt đất đã nối các vùng ngoại ô với đô thị thương mại sầm uất vào năm 1920.", topic: "Transport", difficulty: 2),
            CuratedExampleBank.Entry(sentence: "Designers from forty nations showcase textiles inside the lakeside metropolis.", translation: "Các nhà thiết kế từ bốn mươi quốc gia trưng bày vải vóc tại đô thị lớn ven hồ.", topic: "Culture", difficulty: 2),
            CuratedExampleBank.Entry(sentence: "A single botanical garden offers birds shelter inside the noisy metropolis.", translation: "Một vườn bách thảo duy nhất mang lại nơi trú ẩn cho chim muông giữa đại đô thị ồn ã.", topic: "Environment", difficulty: 2),
            CuratedExampleBank.Entry(sentence: "Young graduates flock to the financial metropolis seeking technology apprenticeships.", translation: "Sinh viên mới ra trường đổ về đô thị tài chính để tìm cơ hội thực tập công nghệ.", topic: "Work", difficulty: 2)
        ],
        "suburb": [
            CuratedExampleBank.Entry(sentence: "They chose a quiet leafy suburb with direct trains to the downtown office.", translation: "Họ chọn một khu ngoại ô xanh mát yên tĩnh có tàu chạy thẳng vào văn phòng trung tâm.", topic: "Housing", difficulty: 2),
            CuratedExampleBank.Entry(sentence: "Evening buses now link every outer suburb with the regional hospital campus.", translation: "Xe buýt buổi tối hiện kết nối mọi vùng ngoại ô phía ngoài với khuôn viên bệnh viện khu vực.", topic: "Transport", difficulty: 2),
            CuratedExampleBank.Entry(sentence: "Saturday farmers markets bring fresh orchards right into the northern suburb.", translation: "Chợ nông sản thứ Bảy mang trái cây tươi từ vườn về ngay khu ngoại ô phía bắc.", topic: "Food", difficulty: 2),
            CuratedExampleBank.Entry(sentence: "Expanding primary schools became urgent after young families moved to the suburb.", translation: "Mở rộng trường tiểu học trở nên cấp bách sau khi nhiều gia đình trẻ chuyển tới vùng ngoại ô.", topic: "Education", difficulty: 2)
        ],
        "outskirts": [
            CuratedExampleBank.Entry(sentence: "Logistics warehouses cluster along highways on the eastern outskirts of town.", translation: "Các kho vận tập trung dọc tuyến cao tốc ở vùng ven phía đông thành phố.", topic: "Work", difficulty: 2),
            CuratedExampleBank.Entry(sentence: "A solar microgrid powers greenhouses located on the dry outskirts.", translation: "Lưới điện mặt trời cỡ nhỏ cấp điện cho các nhà kính đặt ở vùng ven khô hạn.", topic: "Energy", difficulty: 2),
            CuratedExampleBank.Entry(sentence: "Weekend cyclists ride past pine groves on the northern outskirts before breakfast.", translation: "Người đạp xe cuối tuần chạy qua những rừng thông ở vùng rìa phía bắc trước bữa sáng.", topic: "Sport", difficulty: 2),
            CuratedExampleBank.Entry(sentence: "Affordable commuter apartments opened near the tram depot on the outskirts.", translation: "Các căn hộ giá hợp lý cho người đi làm vừa mở gần trạm tàu điện ở ngoại vi thành phố.", topic: "Housing", difficulty: 2)
        ],
        "public health": [
            CuratedExampleBank.Entry(sentence: "Clean drinking water remains the foundation of every effective public health campaign.", translation: "Nước uống sạch vẫn là nền tảng của mọi chiến dịch y tế công cộng hiệu quả.", topic: "Health", difficulty: 2),
            CuratedExampleBank.Entry(sentence: "Clear nutrition labels became a major victory for national public health advocates.", translation: "Nhãn dinh dưỡng rõ ràng trở thành thắng lợi lớn của những người vận động y tế công cộng quốc gia.", topic: "Food", difficulty: 2),
            CuratedExampleBank.Entry(sentence: "Walkable bike corridors improve cardiovascular public health while cutting exhaust fumes.", translation: "Hành lang đi bộ và xe đạp cải thiện sức khỏe tim mạch cộng đồng đồng thời giảm khí thải.", topic: "Cities", difficulty: 2),
            CuratedExampleBank.Entry(sentence: "Vaccination records help public health teams spot coverage gaps before winter.", translation: "Hồ sơ tiêm chủng giúp đội ngũ y tế công cộng phát hiện khoảng trống bao phủ trước mùa đông.", topic: "Science", difficulty: 2)
        ],
        "primary care": [
            CuratedExampleBank.Entry(sentence: "Strong local primary care catches diabetes early before costly hospital stays arise.", translation: "Hệ thống chăm sóc sức khỏe ban đầu vững mạnh phát hiện sớm tiểu đường trước khi phải nằm viện tốn kém.", topic: "Health", difficulty: 2),
            CuratedExampleBank.Entry(sentence: "Mobile nursing vans bring primary care screenings to isolated mountain villages.", translation: "Xe điều dưỡng lưu động đưa dịch vụ khám sàng lọc ban đầu tới các bản làng vùng núi hẻo lánh.", topic: "Transport", difficulty: 2),
            CuratedExampleBank.Entry(sentence: "Increasing grants for family doctors strengthened primary care across rural districts.", translation: "Tăng tài trợ cho bác sĩ gia đình đã củng cố chăm sóc ban đầu ở các huyện nông thôn.", topic: "Government", difficulty: 3),
            CuratedExampleBank.Entry(sentence: "Extended evening clinic hours make primary care easier for hourly shift workers.", translation: "Kéo dài giờ khám buổi tối giúp người lao động theo ca dễ tiếp cận y tế ban đầu hơn.", topic: "Work", difficulty: 2)
        ],
        "higher education": [
            CuratedExampleBank.Entry(sentence: "Need-based grants widen access to higher education for first-generation applicants.", translation: "Học bổng theo hoàn cảnh mở rộng cơ hội tiếp cận giáo dục đại học cho sinh viên thế hệ đầu.", topic: "Education", difficulty: 2),
            CuratedExampleBank.Entry(sentence: "Digital engineering courses help higher education keep pace with workplace software.", translation: "Các khóa kỹ thuật số giúp giáo dục đại học theo kịp phần mềm nơi làm việc.", topic: "Technology", difficulty: 2),
            CuratedExampleBank.Entry(sentence: "Low-interest student loans lowered financial barriers to higher education.", translation: "Khoản vay sinh viên lãi suất thấp đã giảm rào cản tài chính vào bậc đại học.", topic: "Economy", difficulty: 2),
            CuratedExampleBank.Entry(sentence: "Exchange fellowships encourage regional cooperation across Asian higher education campuses.", translation: "Học bổng trao đổi thúc đẩy hợp tác khu vực giữa các trường đại học châu Á.", topic: "Globalisation", difficulty: 3)
        ],
        "vocational training": [
            CuratedExampleBank.Entry(sentence: "Apprenticeships pair classroom theory with practical vocational training in solar installation.", translation: "Chương trình học nghề kết hợp lý thuyết trên lớp với đào tạo nghề thực hành lắp đặt điện mặt trời.", topic: "Work", difficulty: 2),
            CuratedExampleBank.Entry(sentence: "Municipal colleges expanded vocational training for hospitality and culinary graduates.", translation: "Các trường cao đẳng thành phố mở rộng đào tạo nghề cho sinh viên ngành khách sạn và ẩm thực.", topic: "Education", difficulty: 2),
            CuratedExampleBank.Entry(sentence: "Subsidized vocational training helps factory workers transition into automated robotics maintenance.", translation: "Đào tạo nghề được trợ giá giúp công nhân nhà máy chuyển sang bảo trì robot tự động.", topic: "Technology", difficulty: 3),
            CuratedExampleBank.Entry(sentence: "Updated marine safety standards now anchor coastal vocational training programs.", translation: "Các tiêu chuẩn an toàn hàng hải mới hiện là trọng tâm của chương trình đào tạo nghề ven biển.", topic: "Oceans", difficulty: 2)
        ],
        "compulsory education": [
            CuratedExampleBank.Entry(sentence: "Free textbooks support every child throughout nine years of compulsory education.", translation: "Sách giáo khoa miễn phí hỗ trợ mọi trẻ em suốt chín năm giáo dục bắt buộc.", topic: "Education", difficulty: 2),
            CuratedExampleBank.Entry(sentence: "Lawmakers extended compulsory education to age eighteen to strengthen youth literacy.", translation: "Các nhà lập pháp kéo dài giáo dục bắt buộc tới tuổi mười tám để nâng cao năng lực đọc viết thanh thiếu niên.", topic: "Government", difficulty: 3),
            CuratedExampleBank.Entry(sentence: "Rural bus routes guarantee safe daily attendance during compulsory education.", translation: "Tuyến xe buýt nông thôn bảo đảm việc đi học an toàn hằng ngày trong bậc giáo dục bắt buộc.", topic: "Transport", difficulty: 2),
            CuratedExampleBank.Entry(sentence: "Coding fundamentals recently joined mathematics inside national compulsory education standards.", translation: "Kiến thức lập trình cơ bản gần đây đã gia nhập môn toán trong chuẩn giáo dục bắt buộc quốc gia.", topic: "Technology", difficulty: 2)
        ],
        "nuclear family": [
            CuratedExampleBank.Entry(sentence: "Two-bedroom city flats mainly suit a small nuclear family commuting nearby.", translation: "Căn hộ hai phòng ngủ trong thành phố chủ yếu phù hợp với gia đình hạt nhân nhỏ đi làm gần đó.", topic: "Housing", difficulty: 2),
            CuratedExampleBank.Entry(sentence: "A nuclear family often relies on school nurseries when both parents work full time.", translation: "Gia đình hạt nhân thường nhờ tới nhà trẻ của trường khi cả hai vợ chồng làm toàn thời gian.", topic: "Family", difficulty: 2),
            CuratedExampleBank.Entry(sentence: "Sunday video calls connect each nuclear family with grandparents living abroad.", translation: "Cuộc gọi video Chủ nhật kết nối từng gia đình hạt nhân với ông bà đang sống ở nước ngoài.", topic: "Communication", difficulty: 2),
            CuratedExampleBank.Entry(sentence: "Rising urban housing prices reshaped where a young nuclear family can settle.", translation: "Giá nhà đô thị tăng cao đã định hình lại nơi một gia đình hạt nhân trẻ có thể an cư.", topic: "Economy", difficulty: 2)
        ],
        "extended family": [
            CuratedExampleBank.Entry(sentence: "Sharing meals with an extended family reduces loneliness for retired grandparents.", translation: "Cùng dùng bữa trong đại gia đình giúp giảm cảm giác cô đơn cho ông bà đã nghỉ hưu.", topic: "Family", difficulty: 2),
            CuratedExampleBank.Entry(sentence: "Lunar New Year draws the entire extended family back to the countryside village.", translation: "Tết Nguyên đán đưa cả đại gia đình sum họp trở về ngôi làng quê hương.", topic: "Culture", difficulty: 2),
            CuratedExampleBank.Entry(sentence: "Childcare costs stay lower when an extended family lives within walking distance.", translation: "Chi phí trông trẻ giữ ở mức thấp khi đại gia đình sống cách nhau một quãng đi bộ.", topic: "Finance", difficulty: 2),
            CuratedExampleBank.Entry(sentence: "Traditional courtyard homes were built to shelter a three-generation extended family.", translation: "Nhà sân vườn truyền thống được xây để che chở cho đại gia đình ba thế hệ.", topic: "Housing", difficulty: 2)
        ],
        "renewable energy": [
            CuratedExampleBank.Entry(sentence: "Battery storage helps grids absorb surplus renewable energy from windy coastal nights.", translation: "Hệ thống pin lưu trữ giúp lưới điện tiếp nhận nguồn năng lượng tái tạo dư thừa vào đêm gió lớn.", topic: "Energy", difficulty: 2),
            CuratedExampleBank.Entry(sentence: "Universities run server clusters powered entirely by certified renewable energy.", translation: "Các trường đại học vận hành cụm máy chủ chạy hoàn toàn bằng năng lượng tái tạo được chứng nhận.", topic: "Technology", difficulty: 2),
            CuratedExampleBank.Entry(sentence: "Long-term contracts attract private investment into offshore renewable energy.", translation: "Hợp đồng dài hạn thu hút vốn đầu tư tư nhân vào năng lượng tái tạo ngoài khơi.", topic: "Economy", difficulty: 3),
            CuratedExampleBank.Entry(sentence: "Shifting buses to renewable energy cuts urban smog during winter inversions.", translation: "Chuyển xe buýt sang năng lượng tái tạo giúp giảm khói bụi đô thị trong mùa đông.", topic: "Environment", difficulty: 2)
        ],
        "carbon footprint": [
            CuratedExampleBank.Entry(sentence: "Seasonal local produce trims the transport carbon footprint of weekly groceries.", translation: "Nông sản địa phương theo mùa giúp cắt giảm dấu chân carbon vận chuyển của thực phẩm hằng tuần.", topic: "Food", difficulty: 2),
            CuratedExampleBank.Entry(sentence: "Overnight sleepers offer business travelers a smaller carbon footprint than short-haul flights.", translation: "Tàu giường nằm qua đêm mang lại cho người đi công tác dấu chân carbon nhỏ hơn chuyến bay ngắn.", topic: "Travel", difficulty: 2),
            CuratedExampleBank.Entry(sentence: "Auditing cloud servers helps software teams measure their yearly carbon footprint.", translation: "Kiểm toán máy chủ đám mây giúp nhóm phần mềm đo lường dấu chân carbon hằng năm.", topic: "Technology", difficulty: 2),
            CuratedExampleBank.Entry(sentence: "Choosing repaired electronics extends product life and shrinks your personal carbon footprint.", translation: "Chọn thiết bị điện tử sửa chữa lại giúp kéo dài vòng đời và thu nhỏ dấu chân carbon cá nhân.", topic: "Environment", difficulty: 2)
        ],
        "biodiversity": [
            CuratedExampleBank.Entry(sentence: "Wildlife overpasses restore forest biodiversity severed by widening rural highways.", translation: "Cầu vượt sinh thái giúp khôi phục đa dạng sinh học rừng bị chia cắt bởi cao tốc mở rộng.", topic: "Environment", difficulty: 3),
            CuratedExampleBank.Entry(sentence: "Coral reef surveys track marine biodiversity recovery inside protected lagoons.", translation: "Khảo sát rạn san hô theo dõi sự phục hồi đa dạng sinh học biển trong các đầm phá được bảo vệ.", topic: "Oceans", difficulty: 3),
            CuratedExampleBank.Entry(sentence: "Hedge-lined meadows protect pollinator biodiversity around organic apple farms.", translation: "Đồng cỏ trồng hàng rào cây xanh bảo vệ đa dạng sinh học loài thụ phấn quanh vườn táo hữu cơ.", topic: "Agriculture", difficulty: 3),
            CuratedExampleBank.Entry(sentence: "Urban wetlands quietly shelter remarkable amphibian biodiversity beside city trails.", translation: "Vùng đất ngập nước đô thị âm thầm che chở cho đa dạng sinh học lưỡng cư đáng kinh ngạc cạnh lối đi.", topic: "Cities", difficulty: 3)
        ],
        "climate change": [
            CuratedExampleBank.Entry(sentence: "Glacier stations provide early climate change measurements across alpine watersheds.", translation: "Các trạm băng hà cung cấp số liệu sớm về biến đổi khí hậu tại những lưu vực núi cao.", topic: "Science", difficulty: 2),
            CuratedExampleBank.Entry(sentence: "Drought-resistant millet helps farmers cope with climate change in semi-arid valleys.", translation: "Giống kê chịu hạn giúp nông dân ứng phó với biến đổi khí hậu ở các thung lũng bán khô hạn.", topic: "Agriculture", difficulty: 2),
            CuratedExampleBank.Entry(sentence: "Coastal seawalls require redesign to handle climate change storm surges.", translation: "Đê biển ven bờ cần được thiết kế lại để chịu được triều cường do biến đổi khí hậu.", topic: "Environment", difficulty: 2),
            CuratedExampleBank.Entry(sentence: "Geography textbooks explain how ocean currents regulate global climate change.", translation: "Sách địa lý giải thích cách các dòng hải lưu điều hòa biến đổi khí hậu toàn cầu.", topic: "Education", difficulty: 2)
        ],
        "inflation": [
            CuratedExampleBank.Entry(sentence: "Rising fuel prices pushed food inflation higher across neighborhood supermarkets.", translation: "Giá nhiên liệu tăng đẩy lạm phát thực phẩm lên cao tại các siêu thị khu phố.", topic: "Economy", difficulty: 2),
            CuratedExampleBank.Entry(sentence: "Central banks raise borrowing rates carefully to cool persistent inflation.", translation: "Ngân hàng trung ương thận trọng nâng lãi suất vay để hạ nhiệt lạm phát kéo dài.", topic: "Finance", difficulty: 3),
            CuratedExampleBank.Entry(sentence: "Salary adjustments must outpace annual inflation to preserve household savings.", translation: "Điều chỉnh tiền lương phải vượt mức lạm phát hằng năm để bảo toàn tiền tiết kiệm hộ gia đình.", topic: "Work", difficulty: 2),
            CuratedExampleBank.Entry(sentence: "Longer shipping delays often trigger temporary inflation in imported electronics.", translation: "Chậm trễ vận chuyển kéo dài thường gây lạm phát tạm thời đối với đồ điện tử nhập khẩu.", topic: "Globalisation", difficulty: 3)
        ],
        "purchasing power": [
            CuratedExampleBank.Entry(sentence: "Lower electricity bills boost rural purchasing power for small appliances.", translation: "Hóa đơn tiền điện giảm giúp tăng sức mua của người dân nông thôn đối với đồ gia dụng nhỏ.", topic: "Economy", difficulty: 2),
            CuratedExampleBank.Entry(sentence: "Stronger local wages lift household purchasing power without extra borrowing.", translation: "Mức lương địa phương vững hơn nâng cao sức mua hộ gia đình mà không cần vay thêm.", topic: "Finance", difficulty: 2),
            CuratedExampleBank.Entry(sentence: "Unchecked currency drops quickly erode overseas purchasing power for students.", translation: "Đồng tiền mất giá nhanh chóng làm xói mòn sức mua ở nước ngoài của sinh viên.", topic: "Education", difficulty: 3),
            CuratedExampleBank.Entry(sentence: "Retailers noticed cautious purchasing power among shoppers after winter rent increases.", translation: "Nhà bán lẻ nhận thấy sức mua thận trọng của khách hàng sau đợt tăng tiền thuê nhà mùa đông.", topic: "Housing", difficulty: 2)
        ],
        "supply chain": [
            CuratedExampleBank.Entry(sentence: "Sourcing timber locally shortened the furniture supply chain by three weeks.", translation: "Lấy nguồn gỗ tại địa phương rút ngắn chuỗi cung ứng đồ nội thất tới ba tuần.", topic: "Work", difficulty: 2),
            CuratedExampleBank.Entry(sentence: "Refrigerated trains strengthen the cold supply chain between coastal ports and clinics.", translation: "Tàu hỏa đông lạnh củng cố chuỗi cung ứng lạnh giữa cảng biển và phòng khám.", topic: "Health", difficulty: 3),
            CuratedExampleBank.Entry(sentence: "Sensors track every temperature change along the vaccine supply chain.", translation: "Cảm biến theo dõi mọi biến động nhiệt độ dọc theo chuỗi cung ứng vắc-xin.", topic: "Science", difficulty: 2),
            CuratedExampleBank.Entry(sentence: "Regional warehouses cushion manufacturers against international supply chain disruptions.", translation: "Kho hàng khu vực giúp nhà sản xuất giảm sốc trước gián đoạn chuỗi cung ứng quốc tế.", topic: "Globalisation", difficulty: 3)
        ],
        "artificial intelligence": [
            CuratedExampleBank.Entry(sentence: "Radiologists test artificial intelligence tools to spot tiny fractures earlier.", translation: "Bác sĩ chẩn đoán hình ảnh thử nghiệm công cụ trí tuệ nhân tạo để phát hiện vết nứt xương nhỏ sớm hơn.", topic: "Health", difficulty: 2),
            CuratedExampleBank.Entry(sentence: "Weather labs pair ocean buoys with artificial intelligence to forecast monsoon floods.", translation: "Phòng thí nghiệm thời tiết kết hợp phao đo biển với trí tuệ nhân tạo để dự báo lũ gió mùa.", topic: "Science", difficulty: 2),
            CuratedExampleBank.Entry(sentence: "Law faculties debate copyright rules surrounding artificial intelligence datasets.", translation: "Khoa luật tranh luận về quy tắc bản quyền xoay quanh bộ dữ liệu trí tuệ nhân tạo.", topic: "Government", difficulty: 3),
            CuratedExampleBank.Entry(sentence: "Local transit control uses artificial intelligence to adjust green signal timing.", translation: "Trung tâm điều hành giao thông địa phương dùng trí tuệ nhân tạo để điều chỉnh nhịp đèn xanh.", topic: "Transport", difficulty: 2)
        ],
        "cybersecurity": [
            CuratedExampleBank.Entry(sentence: "Hospital IT teams rehearse cybersecurity drills to keep emergency records online.", translation: "Nhóm CNTT bệnh viện diễn tập an ninh mạng để giữ hồ sơ cấp cứu luôn hoạt động.", topic: "Health", difficulty: 2),
            CuratedExampleBank.Entry(sentence: "Two-step passkeys give online banking stronger cybersecurity than short text codes.", translation: "Khóa đăng nhập hai bước mang lại an ninh mạng mạnh hơn cho ngân hàng số so với mã tin nhắn ngắn.", topic: "Finance", difficulty: 2),
            CuratedExampleBank.Entry(sentence: "Small publishers often overlook basic cybersecurity until a server crashes.", translation: "Các nhà xuất bản nhỏ thường bỏ qua an ninh mạng cơ bản cho đến khi máy chủ gặp sự cố.", topic: "Media", difficulty: 2),
            CuratedExampleBank.Entry(sentence: "University libraries host cybersecurity clinics for senior citizens each autumn.", translation: "Thư viện đại học tổ chức buổi hướng dẫn an ninh mạng cho người cao tuổi mỗi mùa thu.", topic: "Education", difficulty: 2)
        ],
        "data privacy": [
            CuratedExampleBank.Entry(sentence: "On-device processing protects learner data privacy during offline pronunciation checks.", translation: "Xử lý ngay trên thiết bị bảo vệ quyền riêng tư dữ liệu người học khi kiểm tra phát âm ngoại tuyến.", topic: "Technology", difficulty: 2),
            CuratedExampleBank.Entry(sentence: "New municipal rules tighten data privacy across smart parking cameras.", translation: "Quy định thành phố mới siết chặt quyền riêng tư dữ liệu trên camera bãi đỗ xe thông minh.", topic: "Government", difficulty: 3),
            CuratedExampleBank.Entry(sentence: "Patients ask clear questions about digital data privacy before joining remote trials.", translation: "Bệnh nhân đặt câu hỏi rõ ràng về quyền riêng tư dữ liệu số trước khi tham gia thử nghiệm từ xa.", topic: "Health", difficulty: 2),
            CuratedExampleBank.Entry(sentence: "Transparent consent screens earn customer trust and respect data privacy laws.", translation: "Màn hình xin phép minh bạch tạo niềm tin khách hàng và tôn trọng luật riêng tư dữ liệu.", topic: "Work", difficulty: 2)
        ],
        "work-life balance": [
            CuratedExampleBank.Entry(sentence: "Flexible Friday hours markedly improved work-life balance for working parents.", translation: "Giờ làm thứ Sáu linh hoạt cải thiện rõ rệt cân bằng công việc và cuộc sống cho phụ huynh đi làm.", topic: "Work", difficulty: 2),
            CuratedExampleBank.Entry(sentence: "Silencing chat alerts after seven p.m. protects healthy work-life balance.", translation: "Tắt thông báo nhóm trò chuyện sau bảy giờ tối giúp bảo vệ cân bằng công việc - đời sống lành mạnh.", topic: "Technology", difficulty: 2),
            CuratedExampleBank.Entry(sentence: "Shorter metro commutes leave teachers extra energy and better work-life balance.", translation: "Thời gian đi tàu điện ngắn hơn giúp giáo viên giữ thêm năng lượng và cân bằng cuộc sống tốt hơn.", topic: "Cities", difficulty: 2),
            CuratedExampleBank.Entry(sentence: "Graduates increasingly weigh work-life balance alongside starting salary offers.", translation: "Sinh viên tốt nghiệp ngày càng cân nhắc sự cân bằng công việc - đời sống song hành với mức lương khởi điểm.", topic: "Economy", difficulty: 2)
        ],
        "cultural heritage": [
            CuratedExampleBank.Entry(sentence: "Artisans pass traditional ceramic glazes down as living cultural heritage.", translation: "Các nghệ nhân truyền lại men gốm cổ truyền như một di sản văn hóa sống.", topic: "Culture", difficulty: 2),
            CuratedExampleBank.Entry(sentence: "Responsible walking tours generate funds to restore wooden cultural heritage.", translation: "Các chuyến đi bộ tham quan có trách nhiệm tạo nguồn quỹ tu bổ di sản văn hóa bằng gỗ.", topic: "Tourism", difficulty: 2),
            CuratedExampleBank.Entry(sentence: "High-resolution 3D scans archive fragile cultural heritage before coastal storms strike.", translation: "Ảnh quét 3D độ phân giải cao lưu trữ di sản văn hóa mong manh trước khi bão biển ập tới.", topic: "Technology", difficulty: 3),
            CuratedExampleBank.Entry(sentence: "School folk festivals introduce young pupils to local musical cultural heritage.", translation: "Lễ hội dân gian học đường giới thiệu học sinh nhỏ tuổi tới di sản văn hóa âm nhạc địa phương.", topic: "Education", difficulty: 2)
        ],
        "social mobility": [
            CuratedExampleBank.Entry(sentence: "Affordable preschools remain a proven driver of long-term social mobility.", translation: "Trường mầm non giá hợp lý vẫn là động lực đã được kiểm chứng của dịch chuyển xã hội dài hạn.", topic: "Education", difficulty: 3),
            CuratedExampleBank.Entry(sentence: "Regional rail links widen job markets and encourage upward social mobility.", translation: "Tuyến đường sắt liên vùng mở rộng thị trường việc làm và thúc đẩy dịch chuyển xã hội đi lên.", topic: "Transport", difficulty: 3),
            CuratedExampleBank.Entry(sentence: "Public libraries support social mobility by loaning free exam guides and laptops.", translation: "Thư viện công cộng hỗ trợ dịch chuyển xã hội qua việc cho mượn miễn phí tài liệu ôn thi và máy tính.", topic: "Equality", difficulty: 3),
            CuratedExampleBank.Entry(sentence: "Transparent hiring tests promote social mobility over personal connections.", translation: "Bài kiểm tra tuyển dụng minh bạch thúc đẩy dịch chuyển xã hội thay vì dựa vào quan hệ cá nhân.", topic: "Work", difficulty: 3)
        ],
        "affordable housing": [
            CuratedExampleBank.Entry(sentence: "Transit hubs reserve a quarter of new apartments for affordable housing.", translation: "Các đầu mối giao thông dành một phần tư căn hộ mới cho nhà ở giá phải chăng.", topic: "Housing", difficulty: 2),
            CuratedExampleBank.Entry(sentence: "Modular timber blocks speed up affordable housing construction near factories.", translation: "Khối nhà gỗ lắp ghép đẩy nhanh xây dựng nhà ở giá hợp lý gần khu công nghiệp.", topic: "Cities", difficulty: 2),
            CuratedExampleBank.Entry(sentence: "Retaining nurses downtown depends heavily on expanding affordable housing options.", translation: "Giữ chân điều dưỡng làm việc ở khu trung tâm phụ thuộc nhiều vào việc mở rộng lựa chọn nhà ở vừa túi tiền.", topic: "Health", difficulty: 2),
            CuratedExampleBank.Entry(sentence: "Town councils partner with cooperatives to protect long-term affordable housing.", translation: "Hội đồng thị trấn hợp tác với hợp tác xã để bảo vệ quỹ nhà ở vừa túi tiền dài hạn.", topic: "Government", difficulty: 3)
        ],
        "public transport": [
            CuratedExampleBank.Entry(sentence: "Seamless tap-card transfers encourage drivers to switch to clean public transport.", translation: "Chuyển tuyến mượt mà bằng một thẻ chạm khuyến khích tài xế chuyển sang giao thông công cộng sạch.", topic: "Transport", difficulty: 2),
            CuratedExampleBank.Entry(sentence: "Night owls rely on weekend public transport after concerts finish downtown.", translation: "Người đi chơi khuya trông cậy vào giao thông công cộng cuối tuần sau khi buổi hòa nhạc kết thúc.", topic: "Culture", difficulty: 2),
            CuratedExampleBank.Entry(sentence: "Dedicated bus lanes make public transport more punctual than private cars.", translation: "Làn xe buýt riêng giúp giao thông công cộng đúng giờ hơn ô tô cá nhân.", topic: "Cities", difficulty: 2),
            CuratedExampleBank.Entry(sentence: "Lower student passes keep campus public transport accessible all semester.", translation: "Vé tháng sinh viên giá ưu đãi giúp giao thông công cộng quanh trường luôn dễ tiếp cận suốt học kỳ.", topic: "Education", difficulty: 2)
        ],
        "traffic congestion": [
            CuratedExampleBank.Entry(sentence: "Staggered school start times noticeably ease morning traffic congestion.", translation: "Chia lệch giờ vào học giúp giảm rõ rệt tình trạng ùn tắc giao thông buổi sáng.", topic: "Cities", difficulty: 2),
            CuratedExampleBank.Entry(sentence: "Freight deliveries moved overnight to relieve daytime highway traffic congestion.", translation: "Xe chở hàng chuyển sang giao ban đêm để giải tỏa tắc nghẽn giao thông cao tốc ban ngày.", topic: "Transport", difficulty: 2),
            CuratedExampleBank.Entry(sentence: "Cutting intersection delays reduces fuel wasted during chronic traffic congestion.", translation: "Giảm thời gian chờ đèn đỏ giúp hạn chế nhiên liệu lãng phí trong ùn tắc kéo dài.", topic: "Environment", difficulty: 2),
            CuratedExampleBank.Entry(sentence: "Cycle highways give office commuters a reliable escape from traffic congestion.", translation: "Đường riêng cho xe đạp mang lại cho dân văn phòng lối thoát tin cậy khỏi tắc đường.", topic: "Sport", difficulty: 2)
        ],
        "reliable": [
            CuratedExampleBank.Entry(sentence: "Weather forecasts became far more reliable once offshore radar buoys launched.", translation: "Dự báo thời tiết trở nên đáng tin cậy hơn nhiều khi hệ thống phao ra-đa ngoài khơi hoạt động.", topic: "Science", difficulty: 2),
            CuratedExampleBank.Entry(sentence: "Hospitals require reliable backup generators during coastal typhoon seasons.", translation: "Bệnh viện cần máy phát điện dự phòng đáng tin cậy trong mùa bão ven biển.", topic: "Health", difficulty: 2),
            CuratedExampleBank.Entry(sentence: "A reliable bicycle lock lets students park safely outside lecture halls.", translation: "Một chiếc khóa xe đạp đáng tin cậy giúp sinh viên gửi xe an toàn trước giảng đường.", topic: "Daily Life", difficulty: 1),
            CuratedExampleBank.Entry(sentence: "Local bakers trust reliable flour mills for consistent morning loaves.", translation: "Thợ làm bánh địa phương tin chọn các xưởng xay bột ổn định để có mẻ bánh sáng đồng đều.", topic: "Work", difficulty: 2)
        ],
        "stress": [
            CuratedExampleBank.Entry(sentence: "Outdoor lunch walks lower afternoon stress without costing a single minute of overtime.", translation: "Đi bộ ngoài trời giờ trưa giúp giảm căng thẳng buổi chiều mà không mất phút làm thêm nào.", topic: "Health", difficulty: 2),
            CuratedExampleBank.Entry(sentence: "Clear study schedules remove pre-exam stress for first-year medical students.", translation: "Lịch ôn tập rõ ràng loại bỏ căng thẳng trước kỳ thi cho sinh viên y khoa năm nhất.", topic: "Education", difficulty: 2),
            CuratedExampleBank.Entry(sentence: "Coastal bridges undergo wind-tunnel tests to measure structural steel stress.", translation: "Các cây cầu ven biển trải qua thử nghiệm hầm gió để đo ứng suất thép kết cấu.", topic: "Science", difficulty: 3),
            CuratedExampleBank.Entry(sentence: "Emergency savings protect households from sudden financial stress during repairs.", translation: "Quỹ dự phòng khẩn cấp bảo vệ hộ gia đình khỏi áp lực tài chính đột ngột khi sửa chữa nhà.", topic: "Finance", difficulty: 2)
        ],
        "balcony": [
            CuratedExampleBank.Entry(sentence: "Cherry tomatoes thrive inside ceramic pots along our sunny third-floor balcony.", translation: "Cà chua bi phát triển tươi tốt trong chậu gốm dọc ban công tầng ba nhiều nắng của chúng tôi.", topic: "Housing", difficulty: 1),
            CuratedExampleBank.Entry(sentence: "Guests watched harbour fireworks from the wooden hotel balcony after dinner.", translation: "Du khách ngắm pháo hoa bến cảng từ ban công gỗ của khách sạn sau bữa tối.", topic: "Travel", difficulty: 1),
            CuratedExampleBank.Entry(sentence: "Glass railings keep wind off the apartment balcony while preserving valley views.", translation: "Lan can kính chắn gió cho ban công căn hộ mà vẫn giữ nguyên tầm nhìn ra thung lũng.", topic: "Architecture", difficulty: 2),
            CuratedExampleBank.Entry(sentence: "Neighbours hang woven lanterns across each narrow balcony before the autumn festival.", translation: "Hàng xóm treo đèn lồng mây qua từng ban công nhỏ trước lễ hội mùa thu.", topic: "Culture", difficulty: 2)
        ],
        "affect": [
            CuratedExampleBank.Entry(sentence: "Warm ocean currents can affect coastal rainfall patterns hundreds of miles inland.", translation: "Các dòng hải lưu ấm có thể ảnh hưởng tới quy luật mưa ven biển sâu vào đất liền hàng trăm dặm.", topic: "Environment", difficulty: 2),
            CuratedExampleBank.Entry(sentence: "Missing breakfast did not affect her steady focus during morning interviews.", translation: "Bỏ bữa sáng không làm ảnh hưởng tới sự tập trung vững vàng của cô ấy trong buổi phỏng vấn sáng.", topic: "Work", difficulty: 2),
            CuratedExampleBank.Entry(sentence: "Higher interest rates quickly affect monthly mortgage payments for new buyers.", translation: "Lãi suất cao hơn nhanh chóng tác động tới tiền trả góp mua nhà hằng tháng của người mua mới.", topic: "Economy", difficulty: 2),
            CuratedExampleBank.Entry(sentence: "Noise levels outside classrooms directly affect young children's listening recall.", translation: "Mức độ ồn bên ngoài lớp học ảnh hưởng trực tiếp tới khả năng nghe nhớ của trẻ nhỏ.", topic: "Education", difficulty: 2)
        ],
        "advice": [
            CuratedExampleBank.Entry(sentence: "Following practical nutrition advice helped marathon runners recover faster between races.", translation: "Làm theo lời khuyên dinh dưỡng thiết thực giúp vận động viên ma-ra-tông hồi phục nhanh hơn giữa các giải.", topic: "Sport", difficulty: 2),
            CuratedExampleBank.Entry(sentence: "The pharmacist gave clear storage advice on keeping insulin vials cool.", translation: "Dược sĩ đưa ra lời khuyên bảo quản rõ ràng để giữ các lọ insulin mát.", topic: "Health", difficulty: 2),
            CuratedExampleBank.Entry(sentence: "Veteran journalists offered candid editing advice to campus newspaper reporters.", translation: "Các nhà báo kỳ cựu chia sẻ lời khuyên biên tập thẳng thắn cho phóng viên báo sinh viên.", topic: "Media", difficulty: 2),
            CuratedExampleBank.Entry(sentence: "Always verify legal advice about rental deposits before signing housing contracts.", translation: "Luôn kiểm chứng lời khuyên pháp lý về tiền cọc thuê nhà trước khi ký hợp đồng.", topic: "Housing", difficulty: 2)
        ],
        "disease": [
            CuratedExampleBank.Entry(sentence: "Clean irrigation canals dramatically cut waterborne disease across farming deltas.", translation: "Kênh tưới tiêu sạch giúp giảm mạnh bệnh truyền qua đường nước tại các vùng đồng bằng nông nghiệp.", topic: "Health", difficulty: 2),
            CuratedExampleBank.Entry(sentence: "Mobile clinics screened coastal residents early for preventable heart disease.", translation: "Phòng khám lưu động tầm soát sớm cho cư dân ven biển đối với bệnh tim có thể phòng ngừa.", topic: "Science", difficulty: 2),
            CuratedExampleBank.Entry(sentence: "Botanists isolated resistant wheat strains to stop fungal leaf disease.", translation: "Nhà thực vật học phân lập các giống lúa mì kháng bệnh để chặn bệnh nấm lá.", topic: "Agriculture", difficulty: 3),
            CuratedExampleBank.Entry(sentence: "Balanced daily movement lowers chronic disease risk among desk workers.", translation: "Vận động đều đặn hằng ngày giúp giảm nguy cơ bệnh mạn tính ở nhân viên văn phòng.", topic: "Work", difficulty: 2)
        ],
        "avoid": [
            CuratedExampleBank.Entry(sentence: "Cyclists wear bright reflective vests to avoid dusk collisions along country roads.", translation: "Người đi xe đạp mặc áo phản quang sáng màu để tránh va chạm lúc chạng vạng trên đường quê.", topic: "Transport", difficulty: 2),
            CuratedExampleBank.Entry(sentence: "Rotating practice sentences helps learners avoid memorizing fixed quiz layouts.", translation: "Xoay vòng câu luyện tập giúp người học tránh học vẹt theo bố cục bài kiểm tra cố định.", topic: "Education", difficulty: 2),
            CuratedExampleBank.Entry(sentence: "Drivers take the ring tunnel to avoid historic cobblestone traffic queues.", translation: "Tài xế đi qua đường hầm vành đai để tránh hàng xe ùn tắc trên phố đá cổ.", topic: "Cities", difficulty: 2),
            CuratedExampleBank.Entry(sentence: "Store whole spices in dark jars to avoid losing fragrant essential oils.", translation: "Bảo quản gia vị nguyên hạt trong hũ tối màu để tránh làm bay mất tinh dầu thơm.", topic: "Food", difficulty: 2)
        ],
        "infrastructure": [
            CuratedExampleBank.Entry(sentence: "Flood-resilient rail infrastructure kept suburban hospitals supplied during heavy monsoon rains.", translation: "Hạ tầng đường sắt chống lũ giúp các bệnh viện ngoại ô luôn đủ nguồn cung trong mùa mưa bão lớn.", topic: "Transport", difficulty: 3),
            CuratedExampleBank.Entry(sentence: "Investing early in fibre-optic infrastructure attracts remote design studios to smaller towns.", translation: "Đầu tư sớm vào hạ tầng cáp quang thu hút các xưởng thiết kế làm việc từ xa tới các thị trấn nhỏ.", topic: "Technology", difficulty: 3),
            CuratedExampleBank.Entry(sentence: "Municipal bonds financed underground water infrastructure beneath historic market squares.", translation: "Trái phiếu đô thị tài trợ hệ thống hạ tầng cấp nước ngầm bên dưới quảng trường chợ cổ.", topic: "Cities", difficulty: 3)
        ],
        "legislation": [
            CuratedExampleBank.Entry(sentence: "Updated consumer legislation requires clear repairability ratings on kitchen appliances.", translation: "Pháp luật bảo vệ người tiêu dùng mới yêu cầu ghi rõ mức độ dễ sửa chữa trên đồ gia dụng bếp.", topic: "Government", difficulty: 3),
            CuratedExampleBank.Entry(sentence: "Strict coastal legislation bans untreated industrial outflow near oyster nurseries.", translation: "Quy định pháp luật ven biển nghiêm ngặt cấm xả thải công nghiệp chưa xử lý gần bãi nuôi hàu.", topic: "Oceans", difficulty: 3),
            CuratedExampleBank.Entry(sentence: "Workplace safety legislation guarantees paid rest intervals for crane operators.", translation: "Luật an toàn lao động bảo đảm khoảng nghỉ có lương cho công nhân vận hành cần cẩu.", topic: "Work", difficulty: 3)
        ],
        "subsidy": [
            CuratedExampleBank.Entry(sentence: "A modest heat-pump subsidy helped rural pensioners retire noisy coal stoves.", translation: "Khoản trợ giá máy bơm nhiệt vừa phải đã giúp người hưu trí nông thôn bỏ bếp than ồn ào.", topic: "Energy", difficulty: 3),
            CuratedExampleBank.Entry(sentence: "Critics questioned whether fuel subsidy spending delayed electric tram construction.", translation: "Các nhà phê bình đặt câu hỏi liệu chi trợ giá nhiên liệu có làm chậm việc xây tàu điện hay không.", topic: "Economy", difficulty: 3),
            CuratedExampleBank.Entry(sentence: "Targeted textbook subsidy vouchers reached three thousand low-income primary pupils.", translation: "Phiếu trợ giá sách giáo khoa đúng đối tượng đã đến tay ba nghìn học sinh tiểu học thu nhập thấp.", topic: "Education", difficulty: 3)
        ],
        "globalisation": [
            CuratedExampleBank.Entry(sentence: "Digital translation tools accelerated cultural globalisation among independent film festivals.", translation: "Công cụ dịch thuật số đã thúc đẩy toàn cầu hóa văn hóa giữa các liên hoan phim độc lập.", topic: "Culture", difficulty: 3),
            CuratedExampleBank.Entry(sentence: "Economists study how globalisation spreads green manufacturing patents across continents.", translation: "Các nhà kinh tế nghiên cứu cách toàn cầu hóa lan tỏa bằng sáng chế sản xuất xanh qua các châu lục.", topic: "Globalisation", difficulty: 3),
            CuratedExampleBank.Entry(sentence: "Culinary globalisation brought fresh tropical spices into everyday neighbourhood bakeries.", translation: "Toàn cầu hóa ẩm thực đưa các loại gia vị nhiệt đới tươi vào những tiệm bánh khu phố hằng ngày.", topic: "Food", difficulty: 2)
        ],
        "automation": [
            CuratedExampleBank.Entry(sentence: "Warehouse automation reduced repetitive heavy lifting injuries among night-shift crews.", translation: "Tự động hóa kho bãi giúp giảm chấn thương do mang vác nặng lặp lại ở đội ngũ làm ca đêm.", topic: "Work", difficulty: 2),
            CuratedExampleBank.Entry(sentence: "Careful monitoring ensures laboratory automation flags unusual blood samples immediately.", translation: "Giám sát cẩn trọng bảo đảm tự động hóa phòng xét nghiệm cảnh báo ngay các mẫu máu bất thường.", topic: "Health", difficulty: 3),
            CuratedExampleBank.Entry(sentence: "Trade unions negotiated retraining stipends alongside factory automation upgrades.", translation: "Công đoàn đàm phán trợ cấp đào tạo lại song hành với nâng cấp tự động hóa nhà máy.", topic: "Economy", difficulty: 3)
        ],
        "diagnosis": [
            CuratedExampleBank.Entry(sentence: "Early genetic diagnosis lets cardiologists tailor preventive medication within days.", translation: "Chẩn đoán di truyền sớm cho phép bác sĩ tim mạch điều chỉnh thuốc dự phòng chỉ trong vài ngày.", topic: "Health", difficulty: 3),
            CuratedExampleBank.Entry(sentence: "Portable ultrasound devices speed up emergency diagnosis on remote island ferries.", translation: "Thiết bị siêu âm cầm tay đẩy nhanh chẩn đoán cấp cứu trên các chuyến phà đảo xa.", topic: "Science", difficulty: 3),
            CuratedExampleBank.Entry(sentence: "Clear mechanical diagnosis saved the community workshop from replacing healthy motors.", translation: "Chẩn đoán cơ khí chính xác giúp xưởng cộng đồng tránh thay nhầm những động cơ còn tốt.", topic: "Work", difficulty: 2)
        ],
        "emission": [
            CuratedExampleBank.Entry(sentence: "Electrifying harbour tugs delivers an immediate drop in diesel emission.", translation: "Điện hóa tàu kéo bến cảng mang lại mức giảm tức thì về phát thải dầu diesel.", topic: "Oceans", difficulty: 3),
            CuratedExampleBank.Entry(sentence: "Annual tailpipe checks keep passenger van emission levels within city limits.", translation: "Kiểm định ống xả hằng năm giữ mức phát thải của xe chở khách trong giới hạn thành phố.", topic: "Transport", difficulty: 2),
            CuratedExampleBank.Entry(sentence: "District heating networks cut winter carbon emission across older brick apartments.", translation: "Mạng lưới sưởi ấm khu vực cắt giảm phát thải carbon mùa đông tại các chung cư gạch cũ.", topic: "Energy", difficulty: 2)
        ]
    ]
}
