# 서명과 배포

Cleaner를 서명하고 배포하는 데 필요한 인증서와 열쇠가 어디에 있는지 적어 둔다. 방식은 Ripple과 같다.

맥이 서명과 공증을 맡고, GitHub Actions가 업데이트 서명을 맡는다. 그래서 맥마다 열쇠를 옮기지 않아도 된다.

| 이름 | 하는 일 | 있는 곳 |
| --- | --- | --- |
| Developer ID Application 인증서 | App Store 밖에서 나눠 주는 앱에 서명 | 애플 서버 (Xcode 로그인으로 사용) |
| Sparkle 열쇠 | 업데이트 파일이 진짜인지 확인 | GitHub 시크릿 `SPARKLE_PRIVATE_KEY`, 만든 맥의 키체인 |

비밀 값(`.p12`, `.p8`, Sparkle 비밀 열쇠, `Signing.xcconfig`)은 저장소에 올리지 않는다.

## 새 맥 준비하기

1. Xcode, [mise](https://mise.jdx.dev), [GitHub CLI](https://cli.github.com)를 설치하고 `mise trust && mise install`, `gh auth login`을 한다.
2. **Xcode > Settings > Accounts**에서 개발자 계정으로 로그인한다.
3. 서명 팀을 적는다. 이 파일은 저장소에 올라가지 않는다.

   ```sh
   cp Projects/App/Signing.example.xcconfig Projects/App/Signing.xcconfig
   ```

4. 릴리스를 만들지 않는 연습으로 서명과 공증이 되는지 본다.

   ```sh
   scripts/release.sh --dry-run
   ```

## Developer ID 인증서

따로 내려받지 않는다. Xcode에 로그인한 채 `xcodebuild`에 `-allowProvisioningUpdates`를 붙이면 애플이 비밀 열쇠를 보관하는 클라우드 인증서로 서명한다. 그래서 키체인에는 Developer ID 인증서가 보이지 않는다.

`No signing certificate "Developer ID Application" found`나 `Unable to log in with account`가 나오면 **Xcode > Settings > Accounts**에서 다시 로그인한다.

GitHub 서버에는 Xcode 로그인이 없고 클라우드 인증서는 파일로 내보낼 수 없어서, GitHub Actions에서는 앱에 서명하지 않는다.

## Sparkle 열쇠

공개 열쇠는 `Projects/App/Project.swift`의 `SUPublicEDKey`에 있다. 비밀 열쇠는 만든 맥의 키체인에서 계정 이름 `com.indextrown.Cleaner`로 찾는다. Ripple과 다른 열쇠다.

- GitHub 시크릿은 다시 꺼내 볼 수 없으니 비밀 열쇠를 암호 관리자에도 보관한다.
- Sparkle 열쇠와 애플 서명 팀을 한꺼번에 바꾸면 쓰던 앱이 업데이트를 받지 못한다. 하나씩만 바꾼다.

시크릿을 등록할 때는 열쇠를 파일로 내보낸 뒤 바로 지운다. `generate_keys`는 Sparkle 패키지의 `bin` 폴더에 있다.

```sh
generate_keys --account com.indextrown.Cleaner -x key.txt
gh secret set SPARKLE_PRIVATE_KEY --repo indextrown/cleaner < key.txt
rm key.txt
```

## 새 버전 내기

[README의 새 버전 내기](../README.md#새-버전-내기)를 따른다. `appcast.xml`이 없는 릴리스는 공개하지 않는다. 쓰던 앱이 업데이트 목록을 읽지 못한다.

업데이트 목록 서명만 따로 시험하려면 이미 낸 버전으로 연습 실행을 한다. 릴리스는 바뀌지 않는다.

```sh
gh workflow run release.yml -f version=0.1.0 -f dry_run=true
```
