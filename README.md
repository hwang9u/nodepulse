# NodePulse

macOS 메뉴 막대에서 SSH로 연결한 원격 컴퓨터의 CPU, RAM, NVIDIA GPU 사용량을 표시하는 SwiftBar 리소스 모니터입니다.

SSH 설정 파일이나 개인키는 저장소에 넣지 않습니다. 설치할 때 호스트, 사용자, 포트를 인수로 전달하고, 인증은 새 Mac에 이미 설정된 SSH 키를 사용합니다.

## 설치

### 1. SwiftBar 설치

```bash
brew install --cask swiftbar
```

### 2. 저장소를 내려받고 설치

```bash
git clone https://github.com/hwang9u/nodepulse.git
cd nodepulse
./install.sh <host> <user> [port]
```

예:

```bash
./install.sh my-server.example.com monitor 22
```

`install.sh`가 다음을 처리합니다.

- SwiftBar 플러그인을 `~/Documents/SwiftBarPlugins`에 설치
- 입력받은 host/user/port를 로컬 설정 파일에 저장
- SwiftBar 플러그인 폴더 지정
- 로그인 시 SwiftBar 자동 실행 등록

설정 파일은 `groundx-monitor.env`이며 `.gitignore`로 Git에 올라가지 않습니다.

## SSH 인증

새 Mac에서 먼저 아래 접속이 성공해야 합니다.

```bash
ssh -p 22 monitor@my-server.example.com
```

개인키는 저장소에 넣지 말고, 새 Mac에 안전하게 복사하거나 새 키를 만들어 원격 서버에 공개키를 등록하세요.

## 표시 형식

메뉴 막대에는 다음처럼 첫 줄만 고정 표시됩니다.

```text
🖥️ C 12% · R 34% · G  0%
```

상세 정보는 메뉴 막대 항목을 클릭하면 표시됩니다. 플러그인은 30초마다 갱신됩니다.

원격 호스트에 `nvidia-smi`가 없으면 GPU 항목은 `n/a`로 표시됩니다.
