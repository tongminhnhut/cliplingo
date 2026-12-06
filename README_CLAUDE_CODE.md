# Flutter Dev Kit (Cubit + State) — Bộ subagent + skill cho Claude Code

Bộ này biến Claude Code thành một "đội dev Flutter" gồm 8 chuyên gia, mỗi người có kiến thức (skill) riêng, đi từ phân tích task → dựng cấu trúc → data layer (Dio) → Cubit + State → UI (Page/View) → test (bloc_test, mocktail) → review → tạo PR/MR.

> Phần riêng cho Flutter nằm ở mục 0. Các mục sau giải thích chung về subagent và skill.

---

## 0. Phần riêng cho Flutter + Cubit

### Lựa chọn mặc định (sửa trong `CLAUDE.md` và `project-conventions` nếu team bạn khác)
| Hạng mục | Mặc định | Ghi chú |
|---|---|---|
| State management | `flutter_bloc` — **Cubit**, không dùng Bloc event | Chỉ dùng Bloc khi cần event transformer (debounce/throttle phức tạp) |
| State | `Equatable` + `copyWith` + enum `status` | Màn đơn giản có thể dùng `sealed class` |
| Lỗi | Repository trả `Result<T>` (`Ok`/`Err`) với `Failure` sealed | Cubit không bao giờ phải `try/catch` |
| DI | `get_it` | Cubit đăng ký `registerFactory`, không bao giờ singleton |
| Network | `dio` + `json_serializable` | DTO tách khỏi Entity, map ở 1 chỗ |
| Điều hướng | `go_router` | Chỉ điều hướng trong `BlocListener` hoặc callback, không trong Cubit |
| Đa ngôn ngữ | `flutter gen-l10n` (ARB) | Lỗi validate là enum, UI mới dịch ra chữ |
| Test | `bloc_test` + `mocktail` | Widget test dùng `MockCubit` + helper `pumpApp` |

Nếu team bạn dùng `freezed` cho State, `injectable` cho DI hay `fpdart` (`Either`) thay cho `Result`, chỉ cần sửa `project-conventions` và các file template tương ứng — agent sẽ làm theo template.

### 8 luật Cubit mà mọi agent tuân theo
1. Mỗi màn hình/luồng một Cubit; Cubit không gọi Cubit khác.
2. Phụ thuộc truyền qua constructor (interface repository), không gọi `getIt` trong Cubit.
3. Không `BuildContext`, `Navigator`, `ScaffoldMessenger`, `material.dart` trong Cubit — điều hướng/snackbar do `BlocListener` làm.
4. Method public là động từ: `load()`, `loadMore()`, `submit()`, `emailChanged()`.
5. Sau mỗi `await` phải `if (isClosed) return;` trước `emit`.
6. Chặn gọi lặp (đang loading, đang submit, đã hết trang).
7. Huỷ subscription/timer trong `close()`.
8. State bất biến, `props` đầy đủ, list luôn tạo mới.

### Chọn kiểu State
| Màn hình | Kiểu State | Template |
|---|---|---|
| Danh sách, refresh, phân trang | 1 class + enum `status` | `OrdersCubit` |
| Form + validate + submit | 1 class: giá trị field, lỗi field (enum), `FormStatus` | `LoginCubit` |
| Chi tiết tải 1 lần | `sealed class` Loading/Loaded/Error | `OrderDetailCubit` |
| Tìm kiếm gõ tới đâu tìm tới đó | class có `query`, debounce bằng `Timer`, bỏ kết quả cũ | `SearchCubit` |
| Giá trị từ stream (badge giỏ hàng) | kiểu nguyên thuỷ, subscribe trong constructor | `CartBadgeCubit` |

Quy tắc nhanh: nếu UI cần **giữ dữ liệu cũ khi đang tải mới** (kéo để refresh, tải thêm, refresh lỗi) → dùng 1 class + `status`. Sealed state sẽ làm mất dữ liệu cũ.

### Ví dụ gọi cho Flutter
```
/dev-workflow PROJ-45 Màn hình danh sách đơn hàng, kéo để refresh, cuộn để tải thêm, bấm vào xem chi tiết
@agent-logic-developer tạo LoginCubit theo plan PROJ-46, validate email và mật khẩu tối thiểu 8 ký tự
@agent-test-engineer viết bloc_test cho lib/features/cart/presentation/cubit/
/review PROJ-45
```

---

## A. Workflow tự động: để các agent tự làm việc với nhau

### Các agent "nói chuyện" với nhau bằng cách nào?
Subagent **không nhìn thấy hội thoại của nhau**. Bộ kit dùng 3 cơ chế:

| Cơ chế | Ở đâu | Vai trò |
|---|---|---|
| **Bảng bàn giao** (handoff) | `docs/tasks/<ID>/handoff.md` + cột Status trong `plan.md` | Mỗi agent đọc toàn bộ file trước khi làm, ghi thêm 1 mục khi xong: file đã sửa, **chữ ký hàm/State mà agent sau cần dùng**, kết quả test, câu hỏi bị chặn. Skill `handoff-protocol` được nạp sẵn vào cả 8 agent. |
| **Nhạc trưởng** (orchestrator) | `/dev-workflow`, `/dev-review` hoặc `scripts/ai-pipeline.sh` | Quyết định agent nào chạy tiếp, đọc handoff để kiểm tra. `/dev-workflow` dừng khi app chạy trên máy ảo; `/dev-review` lặp review → sửa tối đa 2 vòng rồi tạo PR. |
| **Cổng chất lượng** (hooks) | `.claude/settings.json` + `.claude/hooks/` | Sau mỗi lần ghi file `.dart` → tự `dart format`. Khi agent code định báo "xong" → tự chạy `flutter analyze` + test đã đổi; nếu lỗi, **agent bị giữ lại làm tiếp** (tối đa 3 lần). |

```
            ┌────────────── handoff.md / plan.md (bảng chung) ──────────────┐
            │      ▲ đọc/ghi        ▲ đọc/ghi        ▲ đọc/ghi       ▲      │
 /dev-workflow ─► task-analyst ─► api-developer ─► logic-developer ─► ui-developer ─► test-engineer
   (nhạc trưởng)                     │ hook: analyze + test lỗi → làm lại │
                                     ▼
                          final check ──► build + mở app trên Android emulator / iOS simulator (+ ảnh chụp)
                                     │
                                     ▼  bạn thử app, khi muốn nộp thì gõ:
 /dev-review ─► code-reviewer ──REQUEST CHANGES──► agent phụ trách sửa ──► review lại (≤2 vòng)
                                     │ APPROVE
                                     ▼
                          final check lại (nếu có sửa) ──► pr-creator ──► push + PR trên GitHub
```

### 4 mức tự động — chọn theo nhu cầu

**Mức 1 — Trong Claude Code, có duyệt plan (khuyên dùng khi mới bắt đầu)**
```
/dev-workflow PROJ-45 Màn hình danh sách đơn hàng, kéo để refresh, cuộn tải thêm
```
Dừng hỏi bạn 1 lần: sau khi có plan. Kết thúc khi app đã chạy trên máy ảo; không review, không push.

**Mức 2 — Trong Claude Code, bỏ qua bước duyệt plan**
```
/dev-workflow PROJ-45 auto Màn hình danh sách đơn hàng...
```
Chỉ dừng khi có câu hỏi chặn hoặc final check / máy ảo vẫn lỗi sau 2 lần sửa.
Bị ngắt giữa chừng? Gõ lại `/dev-workflow PROJ-45` — nó đọc `plan.md`/`handoff.md` và **làm tiếp từ chỗ dở**.

**Mức 3 — Chạy ngoài Claude Code bằng script (không cần ngồi canh)**
```bash
brew install jq                       # cần 1 lần
chmod +x scripts/ai-pipeline.sh       # cần 1 lần

scripts/ai-pipeline.sh PROJ-45 "Màn hình danh sách đơn hàng..."   # phân tích rồi dừng
# đọc docs/tasks/PROJ-45/plan.md, sửa nếu cần, rồi:
STAGE=implement scripts/ai-pipeline.sh PROJ-45                    # code + test + final check + máy ảo
STAGE=review scripts/ai-pipeline.sh PROJ-45                       # review/sửa (nửa /dev-review, không tạo PR)

AUTO=1 scripts/ai-pipeline.sh PROJ-45 "..."                       # chạy một mạch, không dừng
```
Script dùng `claude -p` (chế độ không tương tác), mỗi bước lưu log JSON ở `docs/tasks/<ID>/pipeline-logs/`. Bước review trả kết quả có cấu trúc (`--json-schema`) nên script tự biết APPROVE hay REQUEST_CHANGES để lặp sửa. Script **không bao giờ push** — xong thì bạn thử app rồi gõ `/dev-review` (hoặc `/ship`) để tạo PR.
Tuỳ chọn: `EMULATOR=0` (bỏ bước máy ảo), `MAX_FIX_ROUNDS=3`, `DEFAULT_BRANCH=develop`, `BUDGET_USD=5` (giới hạn chi phí mỗi lần gọi).

**Mức 4 — Agent team: các agent nhắn tin trực tiếp và phản biện nhau (thử nghiệm)**
```bash
CLAUDE_CODE_EXPERIMENTAL_AGENT_TEAMS=1 claude
```
rồi gõ `/team-review PROJ-45`: 3 reviewer (`security`, `state`, `ui-tests`) review song song, chuyển phát hiện cho nhau, cố bác bỏ BLOCKER của nhau, rồi gộp thành 1 kết luận.
Lưu ý:
- Chỉ bật biến này **khi cần team**, đừng đặt cố định trong `settings.json`: khi bật, Claude có thể biến subagent thành teammate, mà teammate **không được nạp sẵn skill** từ field `skills:` → phá `/dev-workflow`.
- Team tốn token hơn nhiều, nên dùng cho review/điều tra lỗi, chưa nên dùng để cả team cùng sửa code (dễ ghi đè file của nhau).
- Không chạy được trong `claude -p` (script mức 3).

### Hooks hoạt động thế nào
| Hook | Khi nào | Làm gì |
|---|---|---|
| `format-dart.sh` | Sau mỗi `Edit`/`Write` | `dart format` file `.dart` vừa sửa (bỏ qua file sinh tự động) |
| `verify-subagent.sh` | Khi `api/logic/ui-developer`, `test-engineer`, `architect` định kết thúc | Chạy `flutter analyze` + các file `_test.dart` đã đổi. Lỗi → exit 2 → agent nhận log lỗi và phải sửa. Sau 3 lần vẫn lỗi thì cho dừng, agent phải ghi BLOCKED vào handoff |

| `fvm-env.sh` | Đầu mỗi phiên (`SessionStart`) | Nếu project có `.fvmrc`, đưa SDK đã pin lên đầu PATH → mọi lệnh `flutter`/`dart` của agent dùng đúng version. Clone mới / git worktree không có `.fvm/` thì lấy thẳng từ cache `~/fvm/versions/<version>` (`use-fvm.sh`, các hook khác và `wf.mjs` cũng dùng cách này) |
| `wf-event.mjs` | Mọi prompt, tool call, subagent start/stop | Ghi 1 dòng JSON vào `.dev-workflow/events.jsonl` cho `/workflow-monitor`. Không bao giờ chặn phiên |

Hooks cần `jq` (`brew install jq`) và Node.js 18+; thiếu thì hook tự bỏ qua, không làm hỏng phiên. Đổi số lần thử bằng biến `VERIFY_MAX_RETRIES`. Bộ cài đã tự `chmod +x`.

### Theo dõi live: `/workflow-monitor`
Gõ `/workflow-monitor` → mở `http://127.0.0.1:4317` (chỉ nghe trên máy bạn, chỉ đọc file). Trang tự cập nhật khi `/dev-workflow` chạy ở **bất kỳ** phiên Claude Code nào của project:
- **Stages**: 10 bước (7 của `/dev-workflow` + review, PR của `/dev-review` + rework của `/rework`), bước đang chạy / đang chờ bạn duyệt / bị chặn.
- **Agents**: mỗi agent đang làm gì, model, tool vừa gọi, thời gian chạy, số lần bị quality gate bắt sửa.
- **Coordination**: orchestrator giao việc cho ai (đường nét đứt chạy = đang chạy), và cung handoff = contract agent trước chuyển cho agent sau.
- **Timeline**, **Plan**, **Final check & commits**, **Emulator** (ảnh chụp app trên từng máy ảo), **Review**, **Handoffs** (contract từng bước), **Activity** (log từng tool call, lọc theo agent).

`/workflow-monitor demo` mở dữ liệu mẫu để xem thử; `/workflow-monitor stop` tắt server. Cổng đổi trong `.claude/dev-workflow.json` (`monitor.port`).

### Final check & checkpoint commits
- Sau mỗi stage có thay đổi, orchestrator gọi `node .claude/scripts/wf.mjs checkpoint ...` → 1 commit Conventional. Script **từ chối** commit trên nhánh mặc định hoặc khi có file giống secret (`.env*`, keystore, `key.properties`, `config/prod.json`…).
- Cuối `/dev-workflow` (và lại trong `/dev-review` nếu có sửa): `node .claude/scripts/wf.mjs final-check <TASK-ID>` chạy pub get → codegen → gen-l10n → format → analyze → **chỉ test của phần đã đổi** (file `_test.dart` đổi + `test/<đường dẫn>_test.dart` của mỗi file `lib/` đổi), không build. `--no-tests` bỏ luôn test (dùng ở `/dev-workflow`), `--full` chạy cả suite + build debug. Xem danh sách test: `node .claude/scripts/wf.mjs changed-tests`. Cấu hình trong `.claude/dev-workflow.json`, bước nào không áp dụng thì tự bỏ qua.

### Nếu bạn dùng công cụ chạy nhiều phiên song song (như Orca)
Mỗi phiên Claude Code mở trong repo (hoặc git worktree của repo) đều tự nhận `.claude/` và `CLAUDE.md`. Cách an toàn: **mỗi phiên một task, một nhánh/worktree**, mỗi phiên chạy `/dev-workflow <TASK-ID>` của riêng nó — handoff nằm trong `docs/tasks/<TASK-ID>/` nên các task không giẫm lên nhau.

---

## 1. Ba khái niệm cần phân biệt

| Thành phần | Vị trí | Là gì | Khi nào được nạp |
|---|---|---|---|
| **CLAUDE.md** | gốc repo | "Sổ tay dự án": stack, lệnh build/test, quy ước git | Luôn luôn, cho cả agent chính và subagent |
| **Subagent** | `.claude/agents/<tên>.md` | Một "nhân viên" có system prompt, bộ tool, model riêng, chạy trong **context riêng** | Khi Claude giao việc (tự động theo `description`) hoặc bạn gọi đích danh |
| **Skill** | `.claude/skills/<tên>/SKILL.md` | "Quy trình / kiến thức" đóng gói, có thể kèm file mẫu, script | Khi Claude thấy `description` khớp, khi bạn gõ `/tên`, hoặc **nạp sẵn** vào subagent qua field `skills:` |

Cách nghĩ đơn giản: **subagent = AI làm việc gì (vai trò + quyền hạn)**, **skill = làm thế nào (quy trình + tiêu chuẩn)**.

Lợi ích lớn nhất của subagent: nó đọc hàng chục file trong context riêng rồi chỉ trả về bản tóm tắt, nên cuộc hội thoại chính không bị đầy context.

---

## 2. Giải phẫu một subagent

```markdown
---
name: code-reviewer            # bắt buộc — định danh duy nhất
description: Reviews ...       # bắt buộc — Claude đọc câu này để quyết định có giao việc không
tools: Read, Grep, Glob, Bash  # tool được dùng (bỏ trống = kế thừa tất cả)
model: opus                    # sonnet | opus | haiku | inherit | model ID
color: red                     # màu hiển thị
skills:                        # skill nạp SẴN toàn bộ nội dung khi agent khởi động
  - code-review
  - project-conventions
---

System prompt của agent (vai trò, luật, quy trình, định dạng trả kết quả)
```

Các field nâng cao khác: `disallowedTools`, `permissionMode`, `memory` (user/project/local), `hooks`, `maxTurns`, `isolation: worktree` (chạy trong git worktree tạm), `mcpServers`, `effort`.

**Lưu ý quan trọng về `skills:`**
- Subagent **không kế thừa** skill từ cuộc hội thoại chính. Muốn agent "biết" quy trình nào thì liệt kê trong `skills:`.
- Skill có `disable-model-invocation: true` **không thể** nạp sẵn vào subagent. Vì vậy các skill kiến thức trong bộ này đều để mặc định.

## 3. Giải phẫu một skill

```markdown
---
name: review                       # thành lệnh /review
description: Review the current... # Claude dùng để quyết định khi nào tự nạp
argument-hint: "[TASK-ID]"         # gợi ý tham số khi gõ /
disable-model-invocation: true     # chỉ chạy khi BẠN gõ lệnh (dùng cho việc có tác dụng phụ)
user-invocable: false              # ẩn khỏi menu / (dùng cho skill kiến thức nền)
context: fork                      # chạy trong subagent riêng
agent: code-reviewer               # ...cụ thể là subagent này
background: false                  # chờ kết quả trả về ngay trong lượt đó
allowed-tools: Read Grep           # tool được dùng không cần hỏi quyền (trong lượt đó)
---

Nội dung hướng dẫn. Dùng $ARGUMENTS để nhận tham số người dùng gõ.
Tham chiếu file phụ: [checklist.md](checklist.md) — chỉ được đọc khi cần.
```

Mẹo: giữ `SKILL.md` dưới ~500 dòng; phần chi tiết đẩy sang file phụ (template, checklist, ví dụ).

### Hai kiểu kết hợp agent + skill (bộ này dùng cả hai)
1. **Agent nạp skill** (`skills:` trong agent): skill là "kiến thức nghề" của agent. Ví dụ `code-reviewer` luôn mang theo `code-review` + `project-conventions`.
2. **Skill gọi agent** (`context: fork` + `agent:` trong skill): skill là "lệnh bấm nút" chạy một agent. Ví dụ `/review` → chạy `code-reviewer`.

---

## 4. Cấu trúc bộ kit

```
CLAUDE.md                         ← điền stack + lệnh của dự án
scripts/ai-pipeline.sh            ← chạy pipeline không cần tương tác (claude -p)
.claude/
├── hooks/                        ← format-dart.sh, verify-subagent.sh (cổng chất lượng), fvm-env.sh, wf-event.mjs (log cho monitor)
├── scripts/wf.mjs                ← stage events, checkpoint commit an toàn, final check
├── workflow-monitor/             ← server.mjs + index.html (dashboard localhost) + demo/
├── dev-workflow.json             ← nhánh mặc định, cổng monitor, các bước final check, máy ảo (emulator)
├── settings.json                 ← quyền: cho phép git đọc + flutter analyze/test/format + fvm + wf.mjs, cấm force-push, rm -rf, đọc keystore/.env
├── agents/
│   ├── task-analyst.md           (opus)   phân tích task → spec + plan
│   ├── architect.md              (opus)   dựng cấu trúc app/module + ADR
│   ├── api-developer.md          (sonnet) Dio, DTO json_serializable, mapper, repository → Result
│   ├── logic-developer.md        (opus)   Cubit + State, validator, bloc_test
│   ├── ui-developer.md           (sonnet) Page/View, BlocBuilder/Listener, ARB, widget test, đọc Figma
│   ├── test-engineer.md          (sonnet) lấp lỗ hổng test: luồng xuyên layer, error path, coverage
│   ├── code-reviewer.md          (opus)   review read-only, có verdict
│   └── pr-creator.md             (haiku)  commit, push, tạo draft PR/MR
└── skills/
    ├── project-conventions/      cây thư mục lib/, luật Cubit, luật State, Result/Failure, definition of done
    ├── task-analysis/            + spec-template.md, plan-template.md
    ├── app-architecture/         + core-templates.md (Result, Failure, Dio, get_it, go_router, l10n)
    ├── api-integration/          + data-templates.md (Entity, DTO, Api, Repository)
    ├── business-logic/           + cubit-templates.md (list/pagination, form, sealed, search, stream)
    ├── ui-implementation/        + page-templates.md (Page/View, form, sealed screen)
    ├── unit-testing/             + examples.md (blocTest, mocktail, widget test)
    ├── code-review/              + checklist.md (riêng cho Flutter + Cubit)
    ├── pull-request/             + pr-template.md (tự nhận GitHub/GitLab)
    ├── handoff-protocol/         giao thức bàn giao qua docs/tasks/<ID>/handoff.md (nạp sẵn cho 8 agent)
    ├── dev-workflow/             lệnh /dev-workflow — phân tích → code → kiểm tra tĩnh → máy ảo (không test)
    ├── rework/                   lệnh /rework — xử lý feedback sau khi task xong
    ├── test-engineer/            lệnh /test-engineer — chỉ test phần đã đổi
    ├── dev-skills/               lệnh /dev-skills — bảng tất cả lệnh
    ├── dev-review/               lệnh /dev-review — review/sửa (≤2 vòng) → test phần đã đổi → PR GitHub
    ├── workflow-monitor/         lệnh /workflow-monitor — mở dashboard localhost
    ├── team-review/              lệnh /team-review — 3 reviewer dạng agent team
    ├── analyze-task/             lệnh /analyze-task → task-analyst
    ├── review/                   lệnh /review       → code-reviewer
    └── dev-ship/                 lệnh /dev-ship        → pr-creator
```

### Luồng làm việc
```
/dev-workflow PROJ-123
   │
   ├─ task-analyst ──► docs/tasks/PROJ-123/spec.md + plan.md
   │        ⏸ CHỜ BẠN DUYỆT PLAN
   ├─ architect (chỉ khi có item ARCH)
   ├─ api-developer ─► logic-developer ─► ui-developer   (song song nếu plan đã chốt interface)
   ├─ (không chạy test: mỗi agent tự test layer của mình, hook chỉ chạy file test agent đó đổi)
   ├─ static check   ──► pub get, codegen, l10n, format, analyze (--no-tests)
   └─ emulator       ──► build + mở app trên Android emulator / iOS simulator, chụp màn hình
            (sau mỗi stage: 1 checkpoint commit · mọi bước hiện live trên /workflow-monitor)

/dev-review PROJ-123            ← bạn gõ khi đã thử app xong
   ├─ code-reviewer  ──► REQUEST CHANGES → agent phụ trách sửa → review lại (tối đa 2 vòng)
   ├─ test-engineer + final check: chỉ test phần đã đổi, không chạy cả suite, không build (+ máy ảo nếu sửa code app)
   └─ pr-creator ────► push + PR trên GitHub (draft; thêm `ready` để mở ready-for-review, `nopr` để chỉ review)
```

---

## 5. Cài đặt

Kit nằm ở repo riêng `flutter-claude-kit` và được cài vào từng project bằng 1 lệnh:
```bash
<đường-dẫn>/flutter-claude-kit/install.sh <project-flutter>            # cài hoặc cập nhật
<đường-dẫn>/flutter-claude-kit/install.sh <project-flutter> --dry-run  # xem trước
```
Bộ cài copy agents/skills/hooks/scripts/monitor, **merge** `.claude/settings.json` (giữ hook và quyền riêng của project), thêm dòng vào `.gitignore`, tạo `CLAUDE.md` nếu chưa có. File bị ghi đè được backup vào `.claude/.kit-backup/<thời-điểm>/`.

Sau khi cài:
1. Điền các chỗ `<...>` trong `CLAUDE.md` và `defaultBranch` trong `.claude/dev-workflow.json`.
2. Pin Flutter: `fvm use <version>` (tạo `.fvmrc`; `.fvm/` đã được ignore).
3. Sửa `.claude/skills/project-conventions/SKILL.md` cho đúng quy ước team.
4. `gh auth login` (GitHub) hoặc `glab auth login` (GitLab).
5. Repo phải có git và ít nhất 1 commit; mở lại Claude Code trong repo.
6. Commit `.claude/`, `CLAUDE.md`, `.fvmrc` để cả team dùng chung.

## 6. Cách dùng

| Bạn muốn | Gõ |
|---|---|
| Làm 1 task đến khi app chạy trên máy ảo | `/dev-workflow PROJ-123 Thêm đăng nhập bằng OTP` |
| Feedback sau khi xong | `/rework PROJ-123 <feedback>` hoặc `/rework PROJ-123 <số PR>` |
| Chỉ test phần đã đổi | `/test-engineer PROJ-123` |
| Xem tất cả lệnh | `/dev-skills` |
| Review + sửa + tạo PR trên GitHub | `/dev-review PROJ-123` (`ready` = PR sẵn sàng review, `nopr` = chỉ review) |
| Chỉ chạy lại app trên máy ảo | `node .claude/scripts/wf.mjs emulator PROJ-123 [android\|ios]` |
| Xem pipeline chạy live trên trình duyệt | `/workflow-monitor` (tắt: `/workflow-monitor stop`, xem mẫu: `/workflow-monitor demo`) |
| Chỉ phân tích task | `/analyze-task PROJ-123 ...` |
| Review nhánh hiện tại | `/review PROJ-123` |
| Tạo draft PR/MR | `/dev-ship PROJ-123 reviewer: @alice` |
| Gọi đích danh 1 agent | `@agent-ui-developer làm màn hình OrderList theo plan PROJ-123` |
| Nói tự nhiên | "Dùng test-engineer viết test cho thư mục features/cart" |
| Cả phiên chỉ là 1 agent | `claude --agent code-reviewer` |

---

## 7. Nguyên tắc thiết kế (để bạn tự tạo thêm agent/skill)

1. **`description` là thứ quan trọng nhất.** Viết rõ *làm gì* + *khi nào dùng* ("Use after...", "Use when..."). Mô tả mơ hồ → Claude không bao giờ tự giao việc.
2. **Quyền tối thiểu.** Reviewer không có `Write/Edit`; analyst chỉ được ghi vào `docs/tasks/`. Ít tool = ít sai.
3. **Chọn model theo độ khó.** `opus` cho việc cần suy luận (phân tích, kiến trúc, review); `sonnet` cho việc viết code theo plan; `haiku` cho việc đơn giản, chạy nhiều.
4. **Mỗi agent phải tự kiểm chứng.** Luôn kết thúc bằng chạy lint/typecheck/test và báo kết quả thật.
5. **Định dạng trả về cố định.** Agent chính chỉ nhận bản tóm tắt, nên quy định rõ phải trả về gì (file đã đổi, interface, kết quả test, việc còn dở).
6. **Cổng duyệt (gate) cho việc khó hoàn tác.** Push, tạo PR, migration — luôn dừng hỏi người.
7. **Tách kiến thức khỏi vai trò.** Quy trình đặt trong skill để nhiều agent dùng chung (ví dụ `project-conventions` được 8 agent nạp).
8. **Nạp có chọn lọc.** Đừng nhét mọi skill vào mọi agent — mỗi skill nạp sẵn đều tốn context.

## 8. Mở rộng gợi ý
- Thêm `mcpServers` (ví dụ Figma) cho `ui-developer` để lấy design trực tiếp.
- Thêm `isolation: worktree` cho các agent dev nếu muốn chạy song song nhiều task mà không đụng nhau.
- Thêm `memory: project` cho `code-reviewer` để nó nhớ các lỗi lặp lại của team.
- Thêm agent `security-auditor` (tool read-only) dùng skill riêng về OWASP MASVS cho repo mobile.
- Thêm hook `PostToolUse` chạy formatter sau mỗi lần Edit/Write.

## 9. Xử lý sự cố
- **Agent không xuất hiện**: kiểm tra frontmatter YAML hợp lệ, file đúng thư mục `.claude/agents/`, khởi động lại phiên.
- **Claude không tự giao việc**: làm `description` cụ thể hơn, hoặc gọi đích danh bằng `@agent-<tên>`.
- **Lệnh /tên không có**: thư mục skill phải chứa đúng file tên `SKILL.md`.
- **Skill nạp sẵn không có tác dụng**: skill đó có `disable-model-invocation: true` → không nạp sẵn được.

Tài liệu chính thức: https://code.claude.com/docs/en/sub-agents và https://code.claude.com/docs/en/skills
