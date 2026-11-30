# v1.0.0 검증 기록

검증일: 2026-11-30. 이 기록은 v0.6.5 소스를 확장해 만든 v1.0.0 소스 릴리스에 대한 기록입니다. Roblox Studio에서 실제 실행한 결과와 구분합니다.

## 실행한 확인

| 확인 | 결과 | 확인하는 범위 |
| --- | --- | --- |
| Python `unittest` 전체 | 56개 통과 | 모션 보간, 입력 검증, 월드 계산, 분기 검증, HTTP 경계, 모의 OpenAI 응답 |
| JavaScript 문법 | 통과 | `mcp/web/app.js` 구문 |
| 실제 프런트엔드 함수 + 모의 DOM | 3개 통과 | 불러오기 실패 후 기존 상태 보존, 월드 이름 분리, 검증 결과의 반영 |
| 묶은 플러그인의 공유 Lua 문법 | 통과 | `Plugin.luau` 전체와 Studio 모듈 3개를 Lua 5.4 라이브러리로 구문 컴파일 |
| 정확히 같은 WorldLab 엔진의 Python 비교 | 시뮬레이션 33개 + 영향 순위 33개 일치 | 실제 소스에서 추출한 순수 Lua 엔진과 Python의 출력 전체 비교 |
| 추가 대규모 관계 검증 | 통과 | 33/64/256 시스템 연결 사슬과 48 시스템의 밀집 관계에서 진단 제한 처리 |
| 실제 stdio MCP 프로세스 | 통과 | 초기화, 8개 도구 목록, 애니메이션 2종, 월드 시뮬레이션, 영향 순위, 분기 리허설 호출, 잘못된 모션 입력 오류 |
| Roblox XML 소스 왕복 | 통과 | `.rbxmx`에 넣은 Script 소스가 통합 `Plugin.luau`와 정확히 같음 |
| 배포 ZIP | 빌드 스크립트가 검증 | 압축 CRC, 각 파일 SHA-256, 포함된 manifest와 파일 바이트 일치 |

Python 환경은 3.12.14, MCP는 1.29.0, Pydantic은 2.13.4입니다. MCP 의존성에서 `lifespan` 타입 관련 경고가 stderr로 나왔지만 stdio 초기화와 도구 요청은 성공했습니다. 로컬 Director 실행 자체에는 MCP 패키지가 필요하지 않습니다.

## 구체적인 기능 사례

예제 월드는 연료, 주 전원, 예비 전원, 회복 시설, 차량 시설, 대응 허브의 6개 시스템입니다.

| 조건 | 활성 시스템 | 이번 조건으로 영향받는 시스템 | 중단 기능 |
| --- | ---: | ---: | --- |
| 주 전원과 예비 전원 동시 중단 | 1 | 5 | power, healing, vehicles, response |
| 주 전원을 먼저 복구 | 5 | 1 | 없음 |
| 예비 전원을 먼저 복구 | 5 | 1 | 없음 |
| 두 전원 모두 복구 | 6 | 0 | 없음 |

영향 수에는 직접 중단된 시스템도 포함합니다. 연쇄 영향만 나타내는 필드는 `newly_impacted_system_ids`로 별도 제공됩니다. 위 결과는 등록된 기능 관계에 대한 계산이며 실제 게임 플레이 측정값이 아닙니다.

AI 응답 검사에는 정상 JSON, 없는 관절 이름, 없는 시스템 ID, 완료되지 않은 응답, 모델의 거절, 인증 오류, 연결 오류, 리디렉션 거부와 자동 재시도 방지 등을 포함했습니다. 테스트에는 구분 가능한 가짜 키 문자열만 사용했습니다. 실제 사용자 키나 유료 API 요청은 사용하지 않았습니다.

## 아직 확인하지 않은 항목

- Roblox Studio에서의 실제 플러그인 실행, 탭 표시와 선택 동작
- Roblox 엔진에서의 도로 렌더링과 급한 곡선 연결
- 실제 아바타의 출입구, 계단, 층별 이동과 충돌
- 실제 리그의 애니메이션 재생, 자연스러움, 미러 축과 마커 이벤트
- 실제 Studio의 Undo/Redo와 에셋 접근 권한별 가져오기
- 사용자의 API 프로젝트와 실제 모델을 이용한 유료 생성
- 실제 브라우저 화면 렌더링과 반응형 배치의 시각 검증

로컬 브라우저 실행 파일이 없어 직접 렌더링을 실행하지 못했고, 연결된 브라우저는 사용할 수 없었습니다. 별도 브라우저에서도 작업 환경의 로컬 서버에 연결하지 못해 화면을 보았다고 기록하지 않습니다. JavaScript 상태 전환과 HTTP 기능은 위의 별도 테스트로 확인했습니다.

도로와 건물, Motion 편집 코드는 독립 검토를 거쳤습니다. 계단 높이, 두 구간과 중간 참, 바닥 개구부의 연결은 계산상 확인했지만 실제 캐릭터 통과 검증은 `STUDIO_CHECKLIST.md`에서 수행해야 합니다.

Lua 5.4는 Roblox의 Luau 런타임이 아닙니다. 이 프로젝트는 공유 문법으로 작성해 구문 검사와 순수 알고리즘 실행에 사용했으며, 이를 Studio 실행 성공으로 표현하지 않습니다.

## 다시 실행하기

```sh
python -m pip install -r mcp/requirements.txt
python scripts/build_release.py --bundle-only
python -m unittest discover -s mcp -p "test_*.py" -v
node --check mcp/web/app.js
node tests/test_frontend_state.cjs
python scripts/check_studio_logic.py
python scripts/build_release.py
```

`check_studio_logic.py`는 시스템 `liblua5.4`가 있어야 실행됩니다. 없는 환경에서는 해당 검사를 수행했다고 간주하지 말고 Studio의 실제 테스트를 진행하세요.

배포 파일은 GitHub Releases에서 제공하며 Roblox Creator Store 배포는 별도입니다. GitHub의 자동 검사를 통과해도 Studio 실행 검증을 대신하지 않습니다. 실제 프로젝트에 사용하기 전에는 복사본에서 Studio 점검표의 실제 결과를 기록하세요.
