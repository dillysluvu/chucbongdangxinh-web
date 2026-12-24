#!/usr/bin/env bash
# ==============================================================================
# deploy.sh - Tự động tạo repository GitHub và deploy trang web tĩnh lên
# GitHub Pages với custom domain: chucbongdangxinh.live
#
# Cách dùng:
#   chmod +x deploy.sh
#   ./deploy.sh                  # Dùng tên repo mặc định: chucbongdangxinh-web
#   ./deploy.sh ten-repo-cua-ban # Truyền tên repo tùy chỉnh
# ==============================================================================

set -euo pipefail

# Cấu hình cố định
CUSTOM_DOMAIN="chucbongdangxinh.live"
DEFAULT_REPO_NAME="chucbongdangxinh-web"
TARGET_BRANCH="main"

# Thiết lập màu hiển thị (chỉ bật khi chạy trên terminal tương tác)
if [[ -t 1 ]]; then
  GREEN="\033[0;32m"
  YELLOW="\033[1;33m"
  RED="\033[0;31m"
  CYAN="\033[0;36m"
  BOLD="\033[1m"
  RESET="\033[0m"
else
  GREEN=""; YELLOW=""; RED=""; CYAN=""; BOLD=""; RESET=""
fi

info()    { printf "${CYAN}[INFO]${RESET} %s\n" "$*"; }
success() { printf "${GREEN}[OK]${RESET} %s\n" "$*"; }
warn()    { printf "${YELLOW}[LƯU Ý]${RESET} %s\n" "$*"; }
error()   { printf "${RED}[LỖI]${RESET} %s\n" "$*" >&2; }

# ------------------------------------------------------------------------------
# BƯỚC 1: Kiểm tra git, GitHub CLI (gh) và trạng thái đăng nhập gh
# ------------------------------------------------------------------------------
info "Bước 1/8: Kiểm tra công cụ git, gh và trạng thái đăng nhập..."

if ! command -v git >/dev/null 2>&1; then
  error "Máy bạn chưa cài đặt 'git'."
  echo "  → Fedora: sudo dnf install -y git"
  echo "  → Ubuntu/Debian: sudo apt update && sudo apt install -y git"
  exit 1
fi

if ! command -v gh >/dev/null 2>&1; then
  error "Máy bạn chưa cài đặt GitHub CLI ('gh')."
  echo "  → Fedora: sudo dnf install -y gh"
  echo "  → Ubuntu/Debian: sudo apt update && sudo apt install -y gh"
  exit 1
fi

if ! gh auth status >/dev/null 2>&1; then
  error "Bạn chưa đăng nhập GitHub CLI ('gh')."
  echo "  → Hãy chạy lệnh: gh auth login"
  echo "  → Sau khi đăng nhập xong, chạy lại script này."
  exit 1
fi

GH_USER="$(gh api user --jq '.login')"
if [[ -z "${GH_USER}" ]]; then
  error "Không thể lấy tên tài khoản GitHub từ 'gh api user'. Vui lòng đăng nhập lại bằng 'gh auth login'."
  exit 1
fi
success "Đã sẵn sàng! Tài khoản GitHub hiện tại: ${BOLD}${GH_USER}${RESET}"

# ------------------------------------------------------------------------------
# BƯỚC 2: Nhận tên repository từ tham số dòng lệnh (hoặc dùng mặc định)
# ------------------------------------------------------------------------------
REPO_NAME="${1:-$DEFAULT_REPO_NAME}"

# Kiểm tra định dạng tên repository hợp lệ
if [[ ! "$REPO_NAME" =~ ^[A-Za-z0-9._-]+$ ]]; then
  error "Tên repository '${REPO_NAME}' không hợp lệ. Chỉ dùng chữ cái, số, dấu '-', '_' hoặc '.'."
  exit 1
fi
info "Bước 2/8: Sử dụng repository: ${BOLD}${GH_USER}/${REPO_NAME}${RESET}"

# ------------------------------------------------------------------------------
# BƯỚC 3: Tạo file index.html mẫu nếu thư mục hiện tại chưa có
# ------------------------------------------------------------------------------
if [[ ! -f "index.html" ]]; then
  warn "Không tìm thấy 'index.html'. Đang tự động tạo file index.html mẫu tông sáng để test..."
  cat <<'EOF' > index.html
<!DOCTYPE html>
<html lang="vi">
<head>
  <meta charset="UTF-8">
  <meta name="viewport" content="width=device-width, initial-scale=1.0">
  <title>Chúc Bông Đáng Xinh</title>
  <style>
    body {
      margin: 0;
      min-height: 100vh;
      display: grid;
      place-items: center;
      font-family: system-ui, -apple-system, sans-serif;
      background: linear-gradient(160deg, #fffdf9, #f3e8d8);
      color: #2e2520;
      text-align: center;
      padding: 24px;
    }
    .card {
      max-width: 520px;
      padding: 36px 28px;
      background: #fffcf7;
      border: 1px solid #e6d8c3;
      border-radius: 20px;
      box-shadow: 0 18px 40px rgba(84, 58, 30, 0.08);
    }
    h1 { color: #b83c48; margin: 0 0 10px; }
    p  { color: #6e5f53; line-height: 1.6; margin: 0; }
  </style>
</head>
<body>
  <div class="card">
    <h1>Chúc Bông Đáng Xinh ✨</h1>
    <p>Trang web đã được deploy thành công lên GitHub Pages với domain <strong>chucbongdangxinh.live</strong>.</p>
  </div>
</body>
</html>
EOF
  success "Đã tạo file index.html mẫu."
else
  info "Bước 3/8: Đã tìm thấy file index.html sẵn có trong thư mục."
fi

# ------------------------------------------------------------------------------
# BƯỚC 4: Tạo file CNAME chứa chính xác domain chucbongdangxinh.live
# ------------------------------------------------------------------------------
info "Bước 4/8: Tạo file CNAME cho custom domain '${CUSTOM_DOMAIN}'..."
printf '%s\n' "$CUSTOM_DOMAIN" > CNAME

# Tạo .gitignore tối giản nếu chưa có để tránh đẩy file backup lên repo public
if [[ ! -f ".gitignore" ]]; then
  cat <<'EOF' > .gitignore
backup_*/
.backup_*/
*.bak
.DS_Store
Thumbs.db
EOF
  info "Đã tạo .gitignore để bỏ qua các thư mục sao lưu tạm thời."
fi
success "Đã ghi chính xác '${CUSTOM_DOMAIN}' vào file CNAME."

# ------------------------------------------------------------------------------
# BƯỚC 5: Khởi tạo git, cấu hình nhánh main và commit toàn bộ code
# ------------------------------------------------------------------------------
info "Bước 5/8: Khởi tạo git và commit lên nhánh '${TARGET_BRANCH}'..."

if [[ ! -d ".git" ]]; then
  if git init -b "$TARGET_BRANCH" >/dev/null 2>&1; then
    success "Đã khởi tạo git repo mới trên nhánh '${TARGET_BRANCH}'."
  else
    git init >/dev/null
    git branch -M "$TARGET_BRANCH"
    success "Đã khởi tạo git repo mới và chuyển sang nhánh '${TARGET_BRANCH}'."
  fi
else
  git branch -M "$TARGET_BRANCH"
  info "Thư mục đã có sẵn Git; đảm bảo đang dùng nhánh '${TARGET_BRANCH}'."
fi

# Đảm bảo git đã có user.name và user.email để lệnh commit không bị lỗi
if ! git config user.name >/dev/null 2>&1; then
  git config user.name "$GH_USER"
  warn "Chưa cấu hình git user.name → tạm dùng '${GH_USER}' cho repo này."
fi
if ! git config user.email >/dev/null 2>&1; then
  GH_ID="$(gh api user --jq '.id')"
  git config user.email "${GH_ID}+${GH_USER}@users.noreply.github.com"
  warn "Chưa cấu hình git user.email → tạm dùng GitHub noreply email cho repo này."
fi

git add -A

if ! git diff --cached --quiet; then
  COMMIT_MSG="Deploy website ${CUSTOM_DOMAIN} ($(date '+%Y-%m-%d %H:%M:%S'))"
  git commit -m "$COMMIT_MSG"
  success "Đã commit toàn bộ thay đổi: '${COMMIT_MSG}'."
elif ! git rev-parse --verify HEAD >/dev/null 2>&1; then
  error "Không có file nào để commit trong thư mục hiện tại."
  exit 1
else
  info "Không có thay đổi mới so với commit gần nhất; tiếp tục bước đẩy code."
fi

# ------------------------------------------------------------------------------
# BƯỚC 6: Tạo repository public trên GitHub và đẩy code lên (--push)
# ------------------------------------------------------------------------------
info "Bước 6/8: Tạo repository public '${GH_USER}/${REPO_NAME}' và đẩy code..."

if gh repo view "${GH_USER}/${REPO_NAME}" >/dev/null 2>&1; then
  warn "Repository '${GH_USER}/${REPO_NAME}' đã tồn tại trên GitHub. Đang đồng bộ remote và push code..."
  EXPECTED_URL="https://github.com/${GH_USER}/${REPO_NAME}.git"
  if git remote get-url origin >/dev/null 2>&1; then
    CURRENT_URL="$(git remote get-url origin)"
    if [[ "$CURRENT_URL" != *"$REPO_NAME"* ]]; then
      git remote set-url origin "$EXPECTED_URL"
    fi
  else
    git remote add origin "$EXPECTED_URL"
  fi
  git push -u origin "$TARGET_BRANCH"
else
  gh repo create "$REPO_NAME" --public --source=. --remote=origin --push
fi
success "Đã đẩy code thành công lên https://github.com/${GH_USER}/${REPO_NAME}"

# ------------------------------------------------------------------------------
# BƯỚC 7: Gọi GitHub REST API qua gh api để bật GitHub Pages & gắn custom domain
# ------------------------------------------------------------------------------
info "Bước 7/8: Kích hoạt GitHub Pages (nhánh '${TARGET_BRANCH}', gốc '/') và gắn '${CUSTOM_DOMAIN}'..."

# Thử tạo cấu hình GitHub Pages lần đầu; nếu đã bật rồi (HTTP 409) thì chuyển sang PUT để cập nhật
if gh api --method POST "repos/${GH_USER}/${REPO_NAME}/pages" \
  --input - >/dev/null 2>&1 <<EOF
{
  "build_type": "legacy",
  "source": {
    "branch": "${TARGET_BRANCH}",
    "path": "/"
  }
}
EOF
then
  success "Đã bật GitHub Pages trên nhánh '${TARGET_BRANCH}' (thư mục gốc '/')."
else
  info "GitHub Pages có thể đã được bật trước đó; đang cập nhật cấu hình qua PUT..."
fi

# Cập nhật custom domain (cname) và đảm bảo nguồn deploy là nhánh main / gốc "/"
gh api --method PUT "repos/${GH_USER}/${REPO_NAME}/pages" \
  --input - >/dev/null <<EOF
{
  "cname": "${CUSTOM_DOMAIN}",
  "source": {
    "branch": "${TARGET_BRANCH}",
    "path": "/"
  }
}
EOF

success "Đã gắn custom domain '${CUSTOM_DOMAIN}' cho GitHub Pages!"
warn "Chưa bật tự động Enforce HTTPS vì cần chờ DNS Name.com trỏ xong. Sau khi DNS hoạt động, vào Settings → Pages trên GitHub để tick 'Enforce HTTPS'."

# ------------------------------------------------------------------------------
# BƯỚC 8: In danh sách bản ghi DNS để cấu hình trên Name.com
# ------------------------------------------------------------------------------
echo
echo "=============================================================================="
printf "${BOLD}${GREEN}🎉 HOÀN TẤT DEPLOY! CẤU HÌNH DNS TIẾP THEO TRÊN NAME.COM${RESET}\n"
echo "=============================================================================="
echo "Vào Name.com → My Domains → ${CUSTOM_DOMAIN} → Manage DNS Records"
echo "Xóa các bản ghi A / CNAME mặc định (parking) bị trùng rồi thêm 5 bản ghi sau:"
echo
printf "%-8s | %-10s | %-32s | %-8s\n" "Type" "Host" "Answer (Value)" "TTL"
echo "---------|------------|----------------------------------|---------"
printf "%-8s | %-10s | %-32s | %-8s\n" "A" "@" "185.199.108.153" "300"
printf "%-8s | %-10s | %-32s | %-8s\n" "A" "@" "185.199.109.153" "300"
printf "%-8s | %-10s | %-32s | %-8s\n" "A" "@" "185.199.110.153" "300"
printf "%-8s | %-10s | %-32s | %-8s\n" "A" "@" "185.199.111.153" "300"
printf "%-8s | %-10s | %-32s | %-8s\n" "CNAME" "www" "${GH_USER}.github.io" "300"
echo
echo "Lưu ý nhỏ cho Name.com:"
echo "  • Một số giao diện Name.com yêu cầu để TRỐNG ô Host thay vì nhập '@'."
echo "  • Nếu muốn hỗ trợ IPv6 (tùy chọn), có thể thêm 4 bản ghi AAAA:"
echo "    2606:50c0:8000::153, 2606:50c0:8001::153,"
echo "    2606:50c0:8002::153, 2606:50c0:8003::153"
echo
echo "Liên kết kiểm tra:"
echo "  • Repo GitHub : https://github.com/${GH_USER}/${REPO_NAME}"
echo "  • Pages Setup : https://github.com/${GH_USER}/${REPO_NAME}/settings/pages"
echo "  • Pages gốc   : https://${GH_USER}.github.io/${REPO_NAME}/"
echo "  • Custom URL  : https://${CUSTOM_DOMAIN}"
echo "  • Trang cài đặt: https://${CUSTOM_DOMAIN}/settings.html"
echo "=============================================================================="

