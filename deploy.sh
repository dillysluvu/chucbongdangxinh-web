#!/usr/bin/env bash
# ==============================================================================
# deploy.sh — Tự động tạo GitHub repo và deploy web tĩnh lên GitHub Pages
# Custom domain mặc định: chucbongdangxinh.live
# Cách dùng:
#   ./deploy.sh                   -> tạo repo mặc định "chucbongdangxinh-web"
#   ./deploy.sh ten-repo-cua-ban  -> tạo repo với tên tùy chỉnh
# ==============================================================================

set -euo pipefail

# Cấu hình mặc định
DEFAULT_REPO_NAME="chucbongdangxinh-web"
REPO_NAME="${1:-$DEFAULT_REPO_NAME}"
CUSTOM_DOMAIN="chucbongdangxinh.live"
BRANCH_NAME="main"

# Màu sắc in log cho dễ đọc trên terminal Linux
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
RED='\033[0;31m'
CYAN='\033[0;36m'
NC='\033[0m' # Reset màu

info()  { printf "%b[INFO]%b %s\n" "$CYAN" "$NC" "$1"; }
ok()    { printf "%b[OK]%b %s\n" "$GREEN" "$NC" "$1"; }
warn()  { printf "%b[CẢNH BÁO]%b %s\n" "$YELLOW" "$NC" "$1"; }
error() { printf "%b[LỖI]%b %s\n" "$RED" "$NC" "$1" >&2; }

# ------------------------------------------------------------------------------
# BƯỚC 1: Kiểm tra git, GitHub CLI (gh) và trạng thái đăng nhập gh auth status
# ------------------------------------------------------------------------------
info "Bước 1/8: Kiểm tra công cụ cần thiết (git, gh) và đăng nhập GitHub..."

if ! command -v git >/dev/null 2>&1; then
    error "Máy chưa cài 'git'. Hãy cài git trước (ví dụ trên Fedora: sudo dnf install git; Ubuntu/Debian: sudo apt install git)."
    exit 1
fi

if ! command -v gh >/dev/null 2>&1; then
    error "Máy chưa cài GitHub CLI ('gh'). Hãy cài gh trước (ví dụ trên Fedora: sudo dnf install gh; Ubuntu/Debian: sudo apt install gh)."
    exit 1
fi

if ! gh auth status >/dev/null 2>&1; then
    error "GitHub CLI ('gh') chưa đăng nhập!"
    error "Vui lòng chạy lệnh: gh auth login"
    error "Sau khi đăng nhập thành công, hãy chạy lại ./deploy.sh."
    exit 1
fi

GH_USER="$(gh api user --jq '.login' 2>/dev/null || true)"
if [[ -z "$GH_USER" ]]; then
    error "Không lấy được tên tài khoản GitHub. Hãy kiểm tra lại kết nối mạng và quyền token của 'gh auth status'."
    exit 1
fi

ok "Đã sẵn sàng: git, gh (đang đăng nhập tài khoản: ${GH_USER})."

# ------------------------------------------------------------------------------
# BƯỚC 2: Xác định và kiểm tra tên repository
# ------------------------------------------------------------------------------
info "Bước 2/8: Sử dụng tên repository: ${REPO_NAME}"

if [[ ! "$REPO_NAME" =~ ^[A-Za-z0-9._-]+$ ]]; then
    error "Tên repository '${REPO_NAME}' không hợp lệ. Chỉ dùng chữ cái, số, dấu '.', '_' hoặc '-'."
    exit 1
fi

# ------------------------------------------------------------------------------
# BƯỚC 3: Tạo file index.html mẫu tông sáng nếu thư mục hiện tại chưa có
# ------------------------------------------------------------------------------
if [[ ! -f "index.html" ]]; then
    info "Bước 3/8: Chưa thấy index.html, đang tạo file index.html mẫu để test..."
    cat <<EOF > index.html
<!DOCTYPE html>
<html lang="vi">
<head>
  <meta charset="UTF-8" />
  <meta name="viewport" content="width=device-width, initial-scale=1.0" />
  <title>Chúc Bông Đáng Xinh</title>
  <style>
    * { box-sizing: border-box; margin: 0; padding: 0; }
    body {
      min-height: 100vh;
      display: flex;
      align-items: center;
      justify-content: center;
      padding: 24px;
      font-family: system-ui, -apple-system, "Segoe UI", sans-serif;
      background: linear-gradient(160deg, #fffdf9 0%, #f9efe7 100%);
      color: #2e2320;
    }
    .card {
      max-width: 520px;
      width: 100%;
      background: #ffffff;
      border: 1px solid rgba(184, 74, 82, 0.16);
      border-radius: 20px;
      padding: 40px 32px;
      text-align: center;
      box-shadow: 0 20px 50px rgba(88, 56, 46, 0.10);
    }
    h1 { color: #b84a52; font-size: 1.8rem; margin-bottom: 12px; }
    p { line-height: 1.6; color: #6e5b55; }
    .domain {
      display: inline-block;
      margin-top: 18px;
      padding: 6px 14px;
      border-radius: 999px;
      background: #fdf2f2;
      color: #b84a52;
      font-weight: 600;
      font-size: 0.9rem;
    }
  </style>
</head>
<body>
  <main class="card">
    <h1>Chúc mừng Giáng sinh 2026</h1>
    <p>Trang web đã được deploy thành công lên GitHub Pages.</p>
    <span class="domain">${CUSTOM_DOMAIN}</span>
  </main>
</body>
</html>
EOF
    ok "Đã tạo file index.html mẫu."
else
    ok "Bước 3/8: Đã tìm thấy index.html trong thư mục hiện tại."
fi

# ------------------------------------------------------------------------------
# BƯỚC 4: Tạo file CNAME chứa chính xác custom domain
# ------------------------------------------------------------------------------
info "Bước 4/8: Đang tạo/cập nhật file CNAME..."
printf '%s\n' "$CUSTOM_DOMAIN" > CNAME
ok "Đã ghi '${CUSTOM_DOMAIN}' vào file CNAME."

# ------------------------------------------------------------------------------
# BƯỚC 5: Khởi tạo Git và commit toàn bộ code lên nhánh main
# ------------------------------------------------------------------------------
info "Bước 5/8: Khởi tạo Git và commit code lên nhánh '${BRANCH_NAME}'..."

# Kiểm tra thông tin tác giả git để tránh lỗi khi commit lần đầu
if ! git config user.name >/dev/null 2>&1 || ! git config user.email >/dev/null 2>&1; then
    error "Git chưa cấu hình user.name hoặc user.email."
    error "Hãy chạy:"
    error "  git config --global user.name \"Tên của bạn\""
    error "  git config --global user.email \"email-github-cua-ban@example.com\""
    exit 1
fi

if [[ ! -d ".git" ]]; then
    # Thử git init -b main; nếu git phiên bản cũ không hỗ trợ thì fallback sang branch -M
    git init -b "$BRANCH_NAME" >/dev/null 2>&1 || {
        git init >/dev/null
        git branch -M "$BRANCH_NAME"
    }
    ok "Đã khởi tạo repository git cục bộ."
else
    # Đảm bảo nhánh hiện tại tên là main (nếu chưa có commit hoặc đang ở nhánh khác như master)
    CURRENT_BRANCH="$(git branch --show-current || true)"
    if [[ "$CURRENT_BRANCH" != "$BRANCH_NAME" ]]; then
        git branch -M "$BRANCH_NAME"
    fi
fi

# Stage toàn bộ file trong thư mục gốc và commit nếu có thay đổi
git add -A
if ! git diff --cached --quiet; then
    git commit -m "Deploy website lên GitHub Pages (${CUSTOM_DOMAIN})"
    ok "Đã commit toàn bộ code lên nhánh '${BRANCH_NAME}'."
else
    warn "Không có thay đổi mới để commit, bỏ qua bước commit."
fi

# ------------------------------------------------------------------------------
# BƯỚC 6: Tạo repository public trên GitHub và đẩy code lên (--push)
# ------------------------------------------------------------------------------
info "Bước 6/8: Đang tạo repository public '${GH_USER}/${REPO_NAME}' và đẩy code..."

if gh repo view "${GH_USER}/${REPO_NAME}" >/dev/null 2>&1; then
    warn "Repository '${GH_USER}/${REPO_NAME}' đã tồn tại trên GitHub."
    EXPECTED_URL="https://github.com/${GH_USER}/${REPO_NAME}.git"

    if ! git remote get-url origin >/dev/null 2>&1; then
        git remote add origin "$EXPECTED_URL"
    else
        CURRENT_ORIGIN="$(git remote get-url origin)"
        if [[ "$CURRENT_ORIGIN" != *"$GH_USER/$REPO_NAME"* ]]; then
            error "Remote 'origin' hiện tại (${CURRENT_ORIGIN}) không khớp với '${GH_USER}/${REPO_NAME}'."
            error "Hãy đổi tên repo khác hoặc cập nhật remote origin trước khi chạy lại."
            exit 1
        fi
    fi

    git push -u origin "$BRANCH_NAME"
    ok "Đã đẩy code mới nhất lên repo có sẵn."
else
    # Kiểm tra tránh xung đột nếu thư mục đã có remote origin cũ trỏ sang repo khác
    if git remote get-url origin >/dev/null 2>&1; then
        error "Thư mục đã có remote 'origin' ($(git remote get-url origin)). Hãy xóa hoặc dùng thư mục sạch trước khi tạo repo mới."
        exit 1
    fi

    gh repo create "$REPO_NAME" --public --source=. --remote=origin --push
    ok "Đã tạo repo public và đẩy code lên https://github.com/${GH_USER}/${REPO_NAME}"
fi

# ------------------------------------------------------------------------------
# BƯỚC 7: Bật GitHub Pages từ nhánh main (/) và gắn custom domain qua gh api
# ------------------------------------------------------------------------------
info "Bước 7/8: Gọi GitHub REST API để bật GitHub Pages và gắn domain '${CUSTOM_DOMAIN}'..."

# 7a. Gửi POST để kích hoạt GitHub Pages (chấp nhận trường hợp đã bật sẵn - HTTP 409)
set +e
POST_OUTPUT="$(gh api --method POST \
    -H "Accept: application/vnd.github+json" \
    -H "X-GitHub-Api-Version: 2022-11-28" \
    "/repos/${GH_USER}/${REPO_NAME}/pages" \
    --input - 2>&1 <<EOF
{
  "source": {
    "branch": "${BRANCH_NAME}",
    "path": "/"
  }
}
EOF
)"
POST_EXIT=$?
set -e

if [[ $POST_EXIT -ne 0 ]]; then
    if printf '%s' "$POST_OUTPUT" | grep -qiE "already enabled|HTTP 409|409"; then
        warn "GitHub Pages đã được kích hoạt từ trước, chuyển sang cập nhật cấu hình custom domain..."
    else
        error "Không thể bật GitHub Pages. Chi tiết lỗi từ GitHub API:"
        printf '%s\n' "$POST_OUTPUT" >&2
        exit 1
    fi
else
    ok "Đã bật GitHub Pages (nhánh '${BRANCH_NAME}', thư mục gốc '/')."
fi

# 7b. Gửi PUT để đảm bảo nguồn build là main (/) và gắn chính xác custom domain
gh api --method PUT \
    -H "Accept: application/vnd.github+json" \
    -H "X-GitHub-Api-Version: 2022-11-28" \
    "/repos/${GH_USER}/${REPO_NAME}/pages" \
    --input - >/dev/null <<EOF
{
  "cname": "${CUSTOM_DOMAIN}",
  "source": {
    "branch": "${BRANCH_NAME}",
    "path": "/"
  }
}
EOF

ok "Đã gắn custom domain '${CUSTOM_DOMAIN}' cho GitHub Pages."

# ------------------------------------------------------------------------------
# BƯỚC 8: In bảng bản ghi DNS để cấu hình trên Name.com
# ------------------------------------------------------------------------------
printf "\n"
printf "%b========================================================================%b\n" "$GREEN" "$NC"
printf "%b  DEPLOY THÀNH CÔNG!%b\n" "$GREEN" "$NC"
printf "  Repo GitHub   : https://github.com/%s/%s\n" "$GH_USER" "$REPO_NAME"
printf "  Pages mặc định: https://%s.github.io/%s/\n" "$GH_USER" "$REPO_NAME"
printf "  Custom domain : https://%s\n" "$CUSTOM_DOMAIN"
printf "%b========================================================================%b\n\n" "$GREEN" "$NC"

printf "%bBƯỚC 8/8 — CẤU HÌNH BẢN GHI DNS TRÊN NAME.COM:%b\n" "$CYAN" "$NC"
printf "Vào Name.com -> My Domains -> %s -> Manage DNS Records\n" "$CUSTOM_DOMAIN"
printf "Thêm đầy đủ 5 bản ghi sau (TTL mặc định 300):\n\n"

printf "+-------+------------------+------------------------------+-------+\n"
printf "| TYPE  | HOST             | ANSWER (VALUE)               | TTL   |\n"
printf "+-------+------------------+------------------------------+-------+\n"
printf "| A     | (để trống)       | 185.199.108.153              | 300   |\n"
printf "| A     | (để trống)       | 185.199.109.153              | 300   |\n"
printf "| A     | (để trống)       | 185.199.110.153              | 300   |\n"
printf "| A     | (để trống)       | 185.199.111.153              | 300   |\n"
printf "| CNAME | www              | %-28s | 300   |\n" "${GH_USER}.github.io"
printf "+-------+------------------+------------------------------+-------+\n\n"

printf "Lưu ý:\n"
printf "  - Trên Name.com, bản ghi A cho domain gốc (%s) để trống ô Host.\n" "$CUSTOM_DOMAIN"
printf "  - Nếu có bản ghi A/ALIAS/URL Redirect cũ trỏ lung tung cho domain gốc hoặc www, hãy xóa chúng đi.\n"
printf "  - Đợi DNS cập nhật (thường 5-30 phút, tối đa 24 giờ), sau đó vào:\n"
printf "    https://github.com/%s/%s/settings/pages\n" "$GH_USER" "$REPO_NAME"
printf "    và tích chọn 'Enforce HTTPS' để bật SSL miễn phí.\n\n"
