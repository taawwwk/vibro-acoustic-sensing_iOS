import Foundation
import UIKit
internal import Combine

// TODO: 실제 서버 엔드포인트로 교체
let kServerURL = "http://203.255.81.72:10021/acoustic/upload/"

let kObjectTypes: [String] = [
    "책상", "의자", "테이블", "소파",
    "침대/매트리스", "문", "벽", "바닥",
    "창문", "천장", "선반/책장", "옷장",
    "서랍장", "노트북", "모니터", "키보드",
    "마우스", "컵/텀블러", "페트병", "유리병",
    "가방/백팩", "쿠션/베개", "기타"
]

let kMaterialTypes: [String] = [
    "나무", "금속/철", "플라스틱", "유리",
    "천/직물", "가죽", "콘크리트/시멘트",
    "종이/카드보드", "고무/실리콘", "폼/스펀지",
    "기타"
]

class SensingSession: ObservableObject {
    @Published var studentName: String = ""
    @Published var studentID: String = ""
    @Published var objectType: String = kObjectTypes[0]
    @Published var material: String = kMaterialTypes[0]
    @Published var photo: UIImage? = nil
    @Published var audioURL: URL? = nil
    @Published var os: String = "iOS"

    private(set) var recordingTimestamp: String = ""

    func prepareTimestamp() {
        let f = DateFormatter()
        f.dateFormat = "yyyyMMdd_HHmmss"
        recordingTimestamp = f.string(from: Date())
    }

    func resetForNextCollection() {
        objectType = kObjectTypes[0]
        material = kMaterialTypes[0]
        photo = nil
        audioURL = nil
        recordingTimestamp = ""
    }
}
