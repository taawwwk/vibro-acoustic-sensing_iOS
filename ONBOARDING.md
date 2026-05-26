# Acoustic Sensing — 서버 온보딩

## 프로젝트 개요

학부생들이 실내 물체(책상, 의자 등)에 스마트폰을 밀착시켜 10초 햅틱 진동을 발사하고,
그 반향음을 마이크로 녹음해 서버에 전송하는 음향 감지 데이터 수집 시스템.

iOS(Swift) + Android(Kotlin) 클라이언트 앱이 완성된 상태이며,
**Django 서버에 새 앱을 추가해 업로드 수신·저장 API를 구현**하는 작업이 남아 있다.

---

## 클라이언트 → 서버 업로드 스펙

### 엔드포인트
```
POST /api/upload/
Content-Type: multipart/form-data
```

### 전송 필드 (3개 파일)

| 필드명 | 파일명 | MIME | 내용 |
|---|---|---|---|
| `metadata` | `metadata.json` | `application/json` | 수집 메타데이터 |
| `audio` | `{id}_{type}_{material}_{ts}.wav` | `audio/wav` | 48kHz 16-bit mono PCM WAV |
| `photo` | `photo_{ts}.jpg` | `image/jpeg` | 물체 사진 |

### metadata.json 구조
```json
{
  "student_name": "홍길동",
  "student_id": "20210001",
  "object_type": "책상",
  "material": "나무",
  "timestamp": "20260521_143022"
}
```

### 성공 응답
HTTP 200~299 이면 클라이언트가 성공으로 처리하고 로컬 파일 삭제.
실패(그 외 코드)이면 클라이언트에 "서버 오류 (HTTP XXX)" 표시.

---

## 서버에서 해야 할 일

1. `POST /api/upload/` 수신
2. multipart 3개 파일 파싱
3. 파일 저장 경로: `MEDIA_ROOT/collections/{student_id}/{timestamp}/`
   - `metadata.json`
   - `audio.wav`
   - `photo.jpg`
4. DB에 수집 레코드 저장 (선택 사항이지만 권장)
5. 200 OK 반환

---

## 권장 Django 앱 구조

```
acousticdata/          ← 새 Django 앱
  models.py            ← Collection 모델
  views.py             ← upload API view
  urls.py              ← path('api/upload/', ...)
  serializers.py       ← (DRF 사용 시)
```

### 권장 Collection 모델
```python
class Collection(models.Model):
    student_name = models.CharField(max_length=100)
    student_id   = models.CharField(max_length=20)
    object_type  = models.CharField(max_length=50)
    material     = models.CharField(max_length=50)
    timestamp    = models.CharField(max_length=20)
    audio_file   = models.FileField(upload_to=...)
    photo_file   = models.FileField(upload_to=...)
    created_at   = models.DateTimeField(auto_now_add=True)
```

---

## 물체/재질 카테고리 (클라이언트에서 전송되는 값)

**물체 종류 (object_type):**
책상, 의자, 테이블, 소파, 침대/매트리스, 문, 벽, 바닥, 창문, 천장,
선반/책장, 옷장, 서랍장, 노트북, 모니터, 키보드, 마우스,
컵/텀블러, 페트병, 유리병, 가방/백팩, 쿠션/베개, 기타

**재질 (material):**
나무, 금속/철, 플라스틱, 유리, 천/직물, 가죽,
콘크리트/시멘트, 종이/카드보드, 고무/실리콘, 폼/스펀지, 기타

---

## 클라이언트 상수 (서버 URL 교체 필요)

- iOS: `SensingSession.swift` 6번째 줄 `kServerURL`
- Android: `Constants.kt` 3번째 줄 `SERVER_URL`

두 파일 모두 현재 `"https://your-lab-server.com/api/upload"` placeholder 상태.
서버 구축 후 실제 URL로 교체해야 함.
