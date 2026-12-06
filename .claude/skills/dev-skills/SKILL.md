---
name: dev-skills
description: Shows the cheat sheet of every command (slash skill) in this project's development kit, what each one does, when to use it, and the typical flows. Use when the user asks which command to run.
disable-model-invocation: true
---

Print the cheat sheet below to the user exactly as written, in Vietnamese. Do not run any tool and do not add commentary before or after it, except one closing line if the user passed arguments ($ARGUMENTS) asking about a specific command: then also explain that command in more detail by reading its `.claude/skills/<name>/SKILL.md`.

---

# 🧰 Bộ lệnh dev của ClipLingo

## Lệnh bạn gõ (slash command)

| Lệnh | Dùng khi | Làm gì | Tốn |
|---|---|---|---|
| `/dev-workflow <TASK-ID> [auto] <nội dung ticket>` | Có ticket mới | Phân tích (Opus) → [kiến trúc] → API → LOGIC → UI → kiểm tra tĩnh (analyze) → build & mở app trên emulator/simulator. **Dừng chờ bạn duyệt plan** (thêm `auto` để bỏ qua). **Không** chạy test, không review, không tạo PR. | Cao |
| `/dev-review <TASK-ID> [ready \| nopr]` | Đã thử app xong, muốn nộp | code-reviewer review → agent sửa (≤2 vòng) → test-engineer + **chỉ test phần đã đổi** → push + mở PR GitHub (draft; `ready` = ready-for-review; `nopr` = dừng sau review). | Cao |
| `/rework <TASK-ID> <feedback \| số PR \| file ghi chú>` | Task đã xong, có feedback (PR comment, QA, UI lệch, bug, đổi yêu cầu) | Phân loại feedback → giao đúng agent sửa → review lại phần diff mới. Cuối cùng **hỏi bạn** có test phần đã sửa (+ chạy lại emulator nếu đổi code app) và push lên PR hiện có không. | Trung bình |
| `/test-engineer [TASK-ID \| --since <ref>]` | Muốn test riêng, bất cứ lúc nào | Bổ sung test còn thiếu và chạy **chỉ test của phần đã đổi** (không chạy cả suite). | Thấp |
| `/review [TASK-ID \| trọng tâm]` | Muốn review nhanh branch hiện tại | code-reviewer đọc diff so với `main`, trả finding + verdict. Chỉ đọc, không sửa code. | Thấp |
| `/team-review [TASK-ID]` | Muốn review kỹ hơn | 3 reviewer song song (security / state / ui-tests) tranh luận rồi chốt 1 verdict. Cần `CLAUDE_CODE_EXPERIMENTAL_AGENT_TEAMS=1`. | Cao |
| `/analyze-task <TASK-ID hoặc mô tả>` | Chỉ muốn phân tích, chưa code | task-analyst viết `spec.md` + `plan.md`, không implement. | Thấp |
| `/dev-ship [TASK-ID, reviewer, label]` | Muốn tạo PR thủ công, bỏ qua review/test của pipeline | Chạy check (analyze + test phần đã đổi), dọn commit, push, mở **draft PR**. | Thấp |
| `/workflow-monitor [stop \| status \| demo]` | Muốn xem pipeline chạy | Mở dashboard http://127.0.0.1:4317 (stage, agent, handoff, hoạt động trực tiếp). | Không |
| `/dev-skills` | Quên lệnh | In bảng này. | Không |

## Luồng thường dùng

**1. Ticket mới → PR**
```
/dev-workflow TASK-010 <dán nội dung ticket>
   → duyệt plan (trả lời "ok" hoặc góp ý)
   → app tự chạy trên emulator, bạn thử bằng tay
/dev-review TASK-010
   → review + sửa → test phần đã đổi → draft PR
```

**2. Có feedback sau khi xong**
```
/rework TASK-010 video còn bo góc, nền phải đen
/rework TASK-010 42            # 42 = số PR, tự đọc comment
```

**3. Chỉ muốn kiểm tra nhanh**
```
/test-engineer TASK-010        # test phần đã đổi
/review TASK-010               # review lại
```

## Agent (không gõ trực tiếp, các lệnh trên tự gọi)

| Agent | Model | Việc |
|---|---|---|
| task-analyst | **Opus** | Phân tích ticket → spec + plan |
| architect | Sonnet | Dựng module/feature mới, DI, route, ADR |
| api-developer | Sonnet | Data layer: Dio, DTO, mapper, repository |
| logic-developer | Sonnet | Cubit + State |
| ui-developer | Sonnet | Page, widget, ARB, theme |
| test-engineer | Sonnet | Bổ sung test, chỉ phần đã đổi |
| code-reviewer | Sonnet | Review, chỉ đọc |
| pr-creator | Sonnet | Commit, push, mở draft PR |

## Skill kiến thức (agent tự nạp, bạn không cần gọi)
`project-conventions`, `handoff-protocol`, `task-analysis`, `app-architecture`, `api-integration`, `business-logic`, `ui-implementation`, `unit-testing`, `code-review`, `pull-request` — quy ước và cách làm của từng agent.

## Graphify (tiết kiệm token)
Graph của project nằm ở `graphify-out/` (không commit). Agent tự dùng `graphify query/def/callers` thay vì đọc nhiều file.
- Cập nhật sau khi đổi nhiều code: `graphify update .` (nhanh, không tốn token)
- Hỏi thử: `graphify query "luồng import clip"`

## Test: quy tắc
- Mỗi agent developer tự test layer của mình; hook chỉ chạy các file test mà agent đó đổi.
- Test phần đã đổi: `node .claude/scripts/wf.mjs changed-tests --run`
- Full suite + build (chậm, chỉ khi cần): `node .claude/scripts/wf.mjs final-check <TASK-ID> --full`

## File của task
`docs/tasks/<TASK-ID>/`: `spec.md` (yêu cầu) · `plan.md` (việc + trạng thái) · `handoff.md` (agent bàn giao cho nhau) · `review.md` (review mới nhất) · `reviews/round-N.md` (lịch sử review)
