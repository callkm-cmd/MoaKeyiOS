# 삼성 모아키 스타일 iOS 키보드 (`MoaKeyiOS v2`)

### v2 수정 사항
- **풀스크린 해상도 수정**: `LaunchScreen.storyboard` 및 `UILaunchStoryboardName` 추가로 상하 검은 여백 완전 제거
- **앱 아이콘 & 이름 수정**: 1024×1024 `모` 앱 아이콘(`Assets.xcassets`) 추가 및 홈 화면 앱 이름 `모아키` 적용
- **키보드 확장 인식 보강**: `@objc(KeyboardViewController)` 명시, 키보드 표시 이름 `모아키 키보드` 지정, 빌드 시 `PlugIns/MoaKeyKeyboard.appex` 포함 여부 자동 검증

### ⚠️ SideStore / AltStore 설치 시 필독 (키보드가 안 뜰 때!)
SideStore나 AltStore로 `.ipa`를 설치할 때 **"App Extensions"** 팝업이 뜨면 반드시 **`Keep App Extensions` (확장 프로그램 유지)** 를 선택해야 합니다!
`Remove App Extensions`를 누르면 키보드 확장(`MoaKeyKeyboard.appex`)이 삭제되어 설정 앱의 `새로운 키보드 추가` 목록에 나타나지 않습니다.
