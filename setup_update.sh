#!/usr/bin/env bash
# ==============================================================================
# setup_update.sh — Cập nhật chucbongdangxinh.live lên bản Tông Sáng v2
#
# Cách dùng:
#   chmod +x setup_update.sh
#   ./setup_update.sh               # Hỏi chọn chế độ (đầy đủ / vá nhẹ / deploy)
#   ./setup_update.sh --full        # Nâng cấp đầy đủ tông sáng v2 (tự backup & giữ thư cũ)
#   ./setup_update.sh --patch       # Chỉ vá nhẹ index.html cũ + thêm settings.html/deploy.sh
#   ./setup_update.sh --only-deploy # Chỉ tạo/cập nhật deploy.sh
# ==============================================================================

set -euo pipefail

MODE="${1:-ask}"
BACKUP_DIR="backup_$(date '+%Y%m%d_%H%M%S')"
BACKUP_CREATED=0

backup_file() {
  local target="$1"
  if [[ -f "$target" ]]; then
    if [[ "$BACKUP_CREATED" -eq 0 ]]; then
      mkdir -p "$BACKUP_DIR"
      BACKUP_CREATED=1
    fi
    mkdir -p "$BACKUP_DIR/$(dirname "$target")"
    cp -a "$target" "$BACKUP_DIR/$target"
    echo "  [Backup] Đã sao lưu: $target → $BACKUP_DIR/$target"
  fi
}

write_deploy_sh() {
  backup_file "deploy.sh"
  cat <<'__DEPLOY_SH_EOF__' > deploy.sh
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

__DEPLOY_SH_EOF__
  chmod +x deploy.sh
  echo "[OK] Đã tạo/cập nhật file deploy.sh."
}

write_settings_html() {
  cat <<'__SETTINGS_HTML_EOF__' > settings.html
<!DOCTYPE html>
<html lang="vi">
<head>
  <meta charset="UTF-8" />
  <meta name="viewport" content="width=device-width, initial-scale=1.0" />
  <title>Cài đặt trang • Chúc Bông Đáng Xinh</title>
  <link rel="preconnect" href="https://fonts.googleapis.com">
  <link rel="preconnect" href="https://fonts.gstatic.com" crossorigin>
  <link href="https://fonts.googleapis.com/css2?family=Be+Vietnam+Pro:wght@400;500;600;700&family=JetBrains+Mono:wght@400;500&family=Playfair+Display:ital,wght@0,600;0,700;1,500&display=swap" rel="stylesheet">
  <style>
    :root {
      --bg: #faf6f0;
      --surface: #fffdf9;
      --surface-alt: #f4ece1;
      --border: #e5d8c6;
      --text: #2c2420;
      --muted: #76685d;
      --accent: #b88635;
      --accent-soft: #f5ebd9;
      --danger: #bf3f4d;
      --ok: #266b4b;
      --radius: 16px;
    }
    * { box-sizing: border-box; }
    body {
      margin: 0;
      font-family: 'Be Vietnam Pro', system-ui, sans-serif;
      background: linear-gradient(170deg, #fffdf9, #f3eadc);
      color: var(--text);
      min-height: 100vh;
    }
    .topbar {
      position: sticky;
      top: 0;
      z-index: 50;
      background: rgba(255, 253, 249, 0.92);
      backdrop-filter: blur(10px);
      border-bottom: 1px solid var(--border);
      padding: 12px 20px;
      display: flex;
      align-items: center;
      justify-content: space-between;
      gap: 12px;
      flex-wrap: wrap;
    }
    .brand {
      display: flex;
      flex-direction: column;
    }
    .brand strong {
      font-family: 'Playfair Display', Georgia, serif;
      font-size: 1.25rem;
      color: var(--text);
    }
    .brand span { font-size: 0.78rem; color: var(--muted); }
    .actions { display: flex; gap: 8px; flex-wrap: wrap; }

    button, .btn-link {
      font: inherit;
      font-size: 0.86rem;
      font-weight: 500;
      padding: 8px 14px;
      border-radius: 10px;
      border: 1px solid var(--border);
      background: var(--surface);
      color: var(--text);
      cursor: pointer;
      text-decoration: none;
      display: inline-flex;
      align-items: center;
      gap: 6px;
      transition: all 0.16s ease;
    }
    button:hover, .btn-link:hover { border-color: var(--accent); background: var(--surface-alt); }
    button.primary { background: var(--accent); border-color: var(--accent); color: #fff; }
    button.primary:hover { filter: brightness(0.95); }
    button.danger { color: var(--danger); border-color: #ebc9cd; background: #fff7f8; }
    button.danger:hover { background: #fcebec; }
    button.ok { background: var(--ok); border-color: var(--ok); color: #fff; }

    .layout {
      max-width: 1180px;
      margin: 0 auto;
      padding: 22px 18px 60px;
      display: grid;
      grid-template-columns: 230px minmax(0, 1fr);
      gap: 20px;
    }
    .tabs {
      display: flex;
      flex-direction: column;
      gap: 6px;
      position: sticky;
      top: 84px;
      align-self: start;
    }
    .tab-btn {
      justify-content: flex-start;
      padding: 11px 14px;
      border-radius: 12px;
      border: 1px solid transparent;
      background: transparent;
      color: var(--muted);
      font-weight: 500;
      text-align: left;
    }
    .tab-btn:hover { background: var(--surface-alt); color: var(--text); }
    .tab-btn.active {
      background: var(--surface);
      border-color: var(--border);
      color: var(--text);
      font-weight: 600;
      box-shadow: 0 6px 16px rgba(72, 49, 25, 0.06);
    }

    .panel {
      display: none;
      flex-direction: column;
      gap: 18px;
    }
    .panel.active { display: flex; }

    .card {
      background: var(--surface);
      border: 1px solid var(--border);
      border-radius: var(--radius);
      padding: 20px;
      box-shadow: 0 8px 24px rgba(72, 49, 25, 0.04);
    }
    .card h2 {
      margin: 0 0 4px;
      font-size: 1.05rem;
      color: var(--text);
    }
    .card .desc {
      margin: 0 0 16px;
      font-size: 0.85rem;
      color: var(--muted);
      line-height: 1.5;
    }
    .grid-2 { display: grid; grid-template-columns: repeat(2, minmax(0, 1fr)); gap: 14px; }
    .grid-3 { display: grid; grid-template-columns: repeat(3, minmax(0, 1fr)); gap: 12px; }
    .field { display: flex; flex-direction: column; gap: 6px; }
    .field label { font-size: 0.82rem; font-weight: 600; color: var(--text); }
    .field small { font-size: 0.76rem; color: var(--muted); }
    input[type="text"], input[type="url"], input[type="number"], select, textarea {
      width: 100%;
      font: inherit;
      font-size: 0.9rem;
      padding: 9px 12px;
      border-radius: 10px;
      border: 1px solid var(--border);
      background: #fff;
      color: var(--text);
    }
    input[type="color"] {
      width: 100%;
      height: 38px;
      padding: 2px;
      border-radius: 10px;
      border: 1px solid var(--border);
      background: #fff;
      cursor: pointer;
    }
    input[type="range"] { width: 100%; accent-color: var(--accent); }
    textarea { min-height: 170px; font-family: 'JetBrains Mono', ui-monospace, monospace; font-size: 0.85rem; line-height: 1.6; resize: vertical; }

    .toggle-row {
      display: flex;
      align-items: center;
      justify-content: space-between;
      gap: 12px;
      padding: 10px 12px;
      background: var(--bg);
      border: 1px solid var(--border);
      border-radius: 11px;
    }
    .toggle-row .t-text strong { display: block; font-size: 0.88rem; }
    .toggle-row .t-text span { font-size: 0.78rem; color: var(--muted); }
    .switch {
      position: relative;
      width: 44px;
      height: 24px;
      flex: 0 0 auto;
    }
    .switch input { opacity: 0; width: 0; height: 0; }
    .slider {
      position: absolute; inset: 0;
      background: #d6c8b7;
      border-radius: 999px;
      cursor: pointer;
      transition: .2s;
    }
    .slider::before {
      content: "";
      position: absolute;
      height: 18px; width: 18px;
      left: 3px; top: 3px;
      background: #fff;
      border-radius: 50%;
      transition: .2s;
      box-shadow: 0 1px 4px rgba(0,0,0,0.18);
    }
    .switch input:checked + .slider { background: var(--accent); }
    .switch input:checked + .slider::before { transform: translateX(20px); }

    /* Presets */
    .preset-grid { display: grid; grid-template-columns: repeat(auto-fit, minmax(175px, 1fr)); gap: 10px; }
    .preset-btn {
      flex-direction: column;
      align-items: flex-start;
      padding: 12px;
      border-radius: 12px;
      background: #fff;
      gap: 8px;
    }
    .preset-btn.selected { border-color: var(--accent); box-shadow: 0 0 0 2px var(--accent-soft); }
    .swatches { display: flex; gap: 5px; }
    .swatch { width: 20px; height: 20px; border-radius: 999px; border: 1px solid rgba(0,0,0,0.1); }

    /* Footer Live Preview */
    .footer-preview-box {
      border: 1px solid var(--border);
      border-radius: 16px;
      background: var(--surface);
      padding: 18px 22px;
      display: flex;
      align-items: center;
      justify-content: space-between;
      gap: 12px;
      flex-wrap: wrap;
      margin-top: 8px;
    }
    .fp-date { font-family: 'JetBrains Mono', monospace; font-size: 0.78rem; letter-spacing: 0.14em; color: var(--muted); }
    .fp-sign { font-family: 'Playfair Display', Georgia, serif; font-size: 1.05rem; }
    .fp-sign em { color: var(--muted); margin-right: 6px; }
    .fp-sign strong { color: var(--accent); }
    .fp-nav { display: flex; align-items: center; gap: 10px; margin-left: auto; }
    .fp-btn { width: 34px; height: 34px; border-radius: 999px; border: 1px solid var(--border); display: grid; place-items: center; background: #fff; font-size: 0.9rem; }
    .fp-count { font-family: 'JetBrains Mono', monospace; font-size: 0.82rem; color: var(--muted); }

    /* Gifts Editor */
    .gift-item {
      border: 1px solid var(--border);
      border-radius: 14px;
      padding: 16px;
      background: #fff;
      display: flex;
      flex-direction: column;
      gap: 12px;
    }
    .gift-item-head {
      display: flex;
      align-items: center;
      justify-content: space-between;
      gap: 10px;
      flex-wrap: wrap;
    }
    .gift-md-split { display: grid; grid-template-columns: 1fr 1fr; gap: 12px; }
    .md-preview {
      border: 1px solid var(--border);
      border-radius: 10px;
      padding: 12px 14px;
      background: var(--bg);
      min-height: 170px;
      max-height: 300px;
      overflow-y: auto;
      font-size: 0.9rem;
      line-height: 1.65;
    }
    .md-toolbar { display: flex; gap: 6px; flex-wrap: wrap; margin-bottom: 6px; }
    .md-toolbar button { padding: 4px 8px; font-size: 0.78rem; border-radius: 7px; }
    .note-box {
      padding: 12px 14px;
      background: var(--accent-soft);
      border: 1px solid #e7d1a9;
      border-radius: 12px;
      font-size: 0.84rem;
      line-height: 1.55;
      color: #5b4319;
    }
    .toast {
      position: fixed;
      bottom: 20px;
      left: 50%;
      transform: translateX(-50%) translateY(20px);
      background: #2c2420;
      color: #fff;
      padding: 10px 18px;
      border-radius: 999px;
      font-size: 0.85rem;
      opacity: 0;
      pointer-events: none;
      transition: all 0.25s ease;
      z-index: 999;
    }
    .toast.show { opacity: 1; transform: translateX(-50%) translateY(0); }
    .code-out {
      width: 100%;
      min-height: 180px;
      font-family: 'JetBrains Mono', monospace;
      font-size: 0.78rem;
      background: #f8f3ec;
      color: #2c2420;
      padding: 12px;
      border-radius: 10px;
      border: 1px solid var(--border);
    }

    @media (max-width: 860px) {
      .layout { grid-template-columns: 1fr; }
      .tabs { position: static; flex-direction: row; overflow-x: auto; padding-bottom: 6px; }
      .tab-btn { white-space: nowrap; }
      .grid-2, .grid-3, .gift-md-split { grid-template-columns: 1fr; }
    }
  </style>
</head>
<body>
  <header class="topbar">
    <div class="brand">
      <strong>Cài đặt • Chúc Bông Đáng Xinh</strong>
      <span>Tùy chỉnh tông sáng, chân trang lá thư, nhạc nền &amp; xuất data/gifts_config.js</span>
    </div>
    <div class="actions">
      <button type="button" id="btnSaveLocal" class="primary">💾 Lưu xem trước</button>
      <a href="index.html" class="btn-link" target="_blank">👀 Mở trang chính</a>
      <button type="button" id="btnDownloadJs" class="ok">⬇ Tải gifts_config.js</button>
      <button type="button" id="btnCopyJs">📋 Sao chép JS</button>
    </div>
  </header>

  <main class="layout">
    <nav class="tabs" aria-label="Nhóm cài đặt">
      <button type="button" class="tab-btn active" data-tab="footer">✍ Chân trang &amp; Bố cục</button>
      <button type="button" class="tab-btn" data-tab="music">🎵 Nhạc nền</button>
      <button type="button" class="tab-btn" data-tab="theme">🌤 Giao diện tông sáng</button>
      <button type="button" class="tab-btn" data-tab="effects">❄ Cây thông &amp; Hiệu ứng</button>
      <button type="button" class="tab-btn" data-tab="gifts">🎁 Hộp quà &amp; Thư Markdown</button>
      <button type="button" class="tab-btn" data-tab="export">🚀 Xuất &amp; Sao lưu</button>
    </nav>

    <section>
      <!-- TAB 1: FOOTER & UI -->
      <div class="panel active" id="panel-footer">
        <div class="card">
          <h2>Chân trang trong thẻ thư (Ngày • Chữ ký • Điều hướng 1/3)</h2>
          <p class="desc">Chỉnh trực tiếp ngày tháng, lời kết nghiêng, tên người gửi in đậm, số trang và hai nút mũi tên &lt; / &gt; trong thẻ thư.</p>

          <div class="grid-2" style="margin-bottom:14px;">
            <div class="toggle-row">
              <div class="t-text"><strong>Hiện toàn bộ chân trang</strong><span>Tắt nếu muốn thẻ thư tối giản</span></div>
              <label class="switch"><input type="checkbox" id="f_showFooter"><span class="slider"></span></label>
            </div>
            <div class="toggle-row">
              <div class="t-text"><strong>Hiện dòng ngày tháng</strong><span>Ví dụ: 24 • 12 • 2026</span></div>
              <label class="switch"><input type="checkbox" id="f_showDate"><span class="slider"></span></label>
            </div>
            <div class="toggle-row">
              <div class="t-text"><strong>Hiện dòng chữ ký</strong><span>Ví dụ: Yêu em, Anh</span></div>
              <label class="switch"><input type="checkbox" id="f_showSignature"><span class="slider"></span></label>
            </div>
            <div class="toggle-row">
              <div class="t-text"><strong>Hiện nút chuyển thư &lt; &gt;</strong><span>Chuyển nhanh giữa các hộp quà</span></div>
              <label class="switch"><input type="checkbox" id="f_showNavButtons"><span class="slider"></span></label>
            </div>
          </div>

          <div class="grid-3">
            <div class="field">
              <label for="f_dateText">Nội dung ngày tháng</label>
              <input type="text" id="f_dateText" placeholder="24 • 12 • 2026" />
            </div>
            <div class="field">
              <label for="f_signPrefix">Lời kết (chữ nghiêng)</label>
              <input type="text" id="f_signPrefix" placeholder="Yêu em," />
            </div>
            <div class="field">
              <label for="f_signName">Tên người gửi (in đậm)</label>
              <input type="text" id="f_signName" placeholder="Anh" />
            </div>
          </div>

          <div class="grid-2" style="margin-top:14px;">
            <div class="field">
              <label for="f_pageFormat">Định dạng số trang</label>
              <select id="f_pageFormat">
                <option value="{current}/{total}">1/3 (gọn nhẹ)</option>
                <option value="Thư {current} / {total}">Thư 1 / 3</option>
                <option value="Trang {current}/{total}">Trang 1/3</option>
                <option value="hidden">Ẩn số trang</option>
              </select>
            </div>
            <div class="field">
              <label for="ui_openAnimation">Hiệu ứng mở thư</label>
              <select id="ui_openAnimation">
                <option value="spring">Nảy nhẹ (Spring)</option>
                <option value="fade">Mờ dần (Fade)</option>
                <option value="none">Tức thời (Không hiệu ứng)</option>
              </select>
            </div>
          </div>

          <p style="font-size:0.8rem;color:var(--muted);margin:16px 0 4px;">Xem trước trực tiếp chân trang lá thư:</p>
          <div class="footer-preview-box" id="footerPreviewBox">
            <div>
              <div class="fp-date" id="fpDate">24 • 12 • 2026</div>
              <div class="fp-sign" id="fpSign"><em id="fpPrefix">Yêu em,</em><strong id="fpName">Anh</strong></div>
            </div>
            <div class="fp-nav" id="fpNav">
              <div class="fp-btn" id="fpPrev">&lsaquo;</div>
              <span class="fp-count" id="fpCount">1/3</span>
              <div class="fp-btn" id="fpNext">&rsaquo;</div>
            </div>
          </div>
        </div>

        <div class="card">
          <h2>Ẩn/Hiện chữ nhỏ &amp; hai nút góc màn hình</h2>
          <p class="desc">Mặc định đã <strong>TẮT</strong> dòng chữ nhỏ “Gửi tặng em • Giáng sinh 2026” và hai nút nốt nhạc / phát lại để giao diện gọn thoáng.</p>

          <div class="grid-2">
            <div class="toggle-row">
              <div class="t-text"><strong>Dòng chữ nhỏ cuối trang</strong><span>“Gửi tặng em • Giáng sinh 2026” (mặc định TẮT)</span></div>
              <label class="switch"><input type="checkbox" id="s_showSmallCaption"><span class="slider"></span></label>
            </div>
            <div class="field">
              <label for="s_smallCaptionText">Nội dung dòng chữ nhỏ (nếu bật)</label>
              <input type="text" id="s_smallCaptionText" />
            </div>
            <div class="toggle-row">
              <div class="t-text"><strong>Nút nốt nhạc nổi</strong><span>Góc phải dưới (mặc định TẮT)</span></div>
              <label class="switch"><input type="checkbox" id="ui_showMusicButton"><span class="slider"></span></label>
            </div>
            <div class="toggle-row">
              <div class="t-text"><strong>Nút phát lại / reset nổi</strong><span>Góc phải dưới (mặc định TẮT)</span></div>
              <label class="switch"><input type="checkbox" id="ui_showReplayButton"><span class="slider"></span></label>
            </div>
            <div class="toggle-row">
              <div class="t-text"><strong>Nút cài đặt trên trang chính</strong><span>Nên tắt trước khi gửi link cho người nhận</span></div>
              <label class="switch"><input type="checkbox" id="s_showSettingsShortcut"><span class="slider"></span></label>
            </div>
            <div class="toggle-row">
              <div class="t-text"><strong>Nhấn ra ngoài để đóng thư</strong><span>Hỗ trợ cả phím ESC</span></div>
              <label class="switch"><input type="checkbox" id="ui_closeOnBackdrop"><span class="slider"></span></label>
            </div>
          </div>
        </div>
      </div>

      <!-- TAB 2: MUSIC -->
      <div class="panel" id="panel-music">
        <div class="card">
          <h2>Nhạc nền (Hộp nhạc có sẵn hoặc file MP3 riêng)</h2>
          <p class="desc">Dù ẩn nút nốt nhạc ngoài trang chính, nhạc nền vẫn tự phát êm ái ngay khi người nhận chạm màn hình hoặc mở hộp quà đầu tiên.</p>

          <div class="grid-2" style="margin-bottom:14px;">
            <div class="toggle-row">
              <div class="t-text"><strong>Bật nhạc nền</strong><span>Bật/tắt toàn bộ âm thanh</span></div>
              <label class="switch"><input type="checkbox" id="m_enabled"><span class="slider"></span></label>
            </div>
            <div class="toggle-row">
              <div class="t-text"><strong>Tự phát khi chạm lần đầu</strong><span>Tương thích quy định autoplay trên iPhone/Chrome</span></div>
              <label class="switch"><input type="checkbox" id="m_autoplayOnInteract"><span class="slider"></span></label>
            </div>
            <div class="toggle-row">
              <div class="t-text"><strong>Lặp lại vô hạn (Loop)</strong><span>Phát liên tục khi đọc thư</span></div>
              <label class="switch"><input type="checkbox" id="m_loop"><span class="slider"></span></label>
            </div>
            <div class="toggle-row">
              <div class="t-text"><strong>Tự quay về hộp nhạc nếu lỗi MP3</strong><span>Phòng khi file/link nhạc ngoài không tải được</span></div>
              <label class="switch"><input type="checkbox" id="m_fallbackToPreset"><span class="slider"></span></label>
            </div>
          </div>

          <div class="grid-2" style="margin-bottom:14px;">
            <div class="field">
              <label for="m_mode">Nguồn nhạc nền</label>
              <select id="m_mode">
                <option value="preset">Hộp nhạc Giáng sinh (có sẵn, không cần MP3)</option>
                <option value="custom">File nhạc riêng (.mp3 trong assets/ hoặc URL)</option>
                <option value="off">Tắt hoàn toàn</option>
              </select>
            </div>
            <div class="field">
              <label for="m_volume">Âm lượng: <span id="lbl_vol">42%</span></label>
              <input type="range" id="m_volume" min="0" max="1" step="0.02" />
            </div>
          </div>

          <div id="presetMusicFields" class="grid-2" style="margin-bottom:14px;">
            <div class="field">
              <label for="m_presetId">Giai điệu có sẵn</label>
              <select id="m_presetId">
                <option value="we_wish">We Wish You a Merry Christmas</option>
                <option value="jingle_bells">Jingle Bells (Nhẹ nhàng)</option>
                <option value="silent_night">Silent Night (Ấm áp, chậm)</option>
                <option value="soft_chimes">Chuông tuyết mùa đông</option>
                <option value="winter_lullaby">Khúc ru đêm Giáng sinh</option>
              </select>
            </div>
            <div class="field">
              <label for="m_instrument">Âm sắc</label>
              <select id="m_instrument">
                <option value="music_box">Hộp nhạc (Music Box)</option>
                <option value="celesta">Chuông pha lê (Celesta)</option>
                <option value="harp">Đàn hạc (Harp)</option>
                <option value="soft_piano">Piano nhẹ</option>
                <option value="bell">Chuông ngân</option>
              </select>
            </div>
            <div class="field">
              <label for="m_bpm">Tốc độ nhịp (BPM): <span id="lbl_bpm">112</span></label>
              <input type="range" id="m_bpm" min="60" max="165" step="2" />
            </div>
            <div class="field">
              <label for="m_reverb">Độ vang (Reverb): <span id="lbl_reverb">35%</span></label>
              <input type="range" id="m_reverb" min="0" max="0.85" step="0.05" />
            </div>
          </div>

          <div id="customMusicFields" class="grid-2" style="margin-bottom:14px;">
            <div class="field">
              <label for="m_customUrl">Đường dẫn file nhạc hoặc URL trực tiếp (.mp3/.m4a/.ogg)</label>
              <input type="text" id="m_customUrl" placeholder="assets/nhac-nen.mp3" />
              <small>Khuyên dùng: copy file <code>.mp3</code> vào thư mục <code>assets/</code> rồi điền <code>assets/ten-bai.mp3</code>.</small>
            </div>
            <div class="field">
              <label for="m_customStartAt">Bắt đầu từ giây thứ</label>
              <input type="number" id="m_customStartAt" min="0" step="1" value="0" />
            </div>
            <div class="field" style="grid-column: 1 / -1;">
              <label for="m_localPick">Chọn file MP3 trên máy để nghe thử nhanh</label>
              <input type="file" id="m_localPick" accept="audio/*" />
              <small>File chọn ở đây chỉ dùng nghe thử tại trình duyệt; khi deploy hãy chép file vào <code>assets/</code>.</small>
            </div>
          </div>

          <div class="grid-2" style="align-items:center;">
            <div class="field">
              <label for="m_fadeInSeconds">Thời gian nhạc nhỏ dần to lên (Fade-in): <span id="lbl_fade">2.0s</span></label>
              <input type="range" id="m_fadeInSeconds" min="0" max="6" step="0.5" />
            </div>
            <div style="display:flex;gap:10px;padding-top:16px;">
              <button type="button" id="btnPreviewMusic" class="primary">▶ Nghe thử nhạc</button>
              <button type="button" id="btnStopPreviewMusic">⏹ Dừng</button>
            </div>
          </div>
        </div>
      </div>

      <!-- TAB 3: THEME -->
      <div class="panel" id="panel-theme">
        <div class="card">
          <h2>Bộ màu tông sáng có sẵn</h2>
          <p class="desc">Chọn nhanh một bảng màu sáng hài hòa hoặc tinh chỉnh từng màu ở bên dưới.</p>
          <div class="preset-grid" id="presetGrid"></div>
        </div>

        <div class="card">
          <h2>Tiêu đề &amp; Phông chữ</h2>
          <div class="grid-2">
            <div class="field"><label for="s_pageTitle">Tiêu đề tab trình duyệt</label><input type="text" id="s_pageTitle" /></div>
            <div class="field"><label for="s_heroTitle">Tiêu đề chính trên trang</label><input type="text" id="s_heroTitle" /></div>
            <div class="field" style="grid-column: 1 / -1;"><label for="s_heroSubtitle">Dòng phụ dưới tiêu đề</label><input type="text" id="s_heroSubtitle" /></div>
            <div class="toggle-row">
              <div class="t-text"><strong>Hiện tiêu đề chính</strong></div>
              <label class="switch"><input type="checkbox" id="s_showHeroTitle"><span class="slider"></span></label>
            </div>
            <div class="toggle-row">
              <div class="t-text"><strong>Hiện dòng phụ</strong></div>
              <label class="switch"><input type="checkbox" id="s_showHeroSubtitle"><span class="slider"></span></label>
            </div>
            <div class="field">
              <label for="t_headingFont">Phông tiêu đề</label>
              <select id="t_headingFont">
                <option value="Playfair Display">Playfair Display (Cổ điển sang trọng)</option>
                <option value="Lora">Lora (Mềm mại, ấm áp)</option>
                <option value="Cormorant Garamond">Cormorant Garamond (Thơ mộng)</option>
                <option value="Be Vietnam Pro">Be Vietnam Pro (Hiện đại sạch)</option>
              </select>
            </div>
            <div class="field">
              <label for="t_bodyFont">Phông nội dung</label>
              <select id="t_bodyFont">
                <option value="Be Vietnam Pro">Be Vietnam Pro</option>
                <option value="Inter">Inter</option>
                <option value="Plus Jakarta Sans">Plus Jakarta Sans</option>
                <option value="Lora">Lora</option>
              </select>
            </div>
          </div>
        </div>

        <div class="card">
          <h2>Tùy chỉnh chi tiết từng màu sắc</h2>
          <div class="grid-3">
            <div class="field"><label>Nền trên</label><input type="color" id="t_bgTop" /></div>
            <div class="field"><label>Nền dưới</label><input type="color" id="t_bgBottom" /></div>
            <div class="field"><label>Nền thẻ thư</label><input type="color" id="t_surface" /></div>
            <div class="field"><label>Màu nhấn chính (Chữ ký / Sao)</label><input type="color" id="t_accent" /></div>
            <div class="field"><label>Màu nhấn phụ (Quả châu)</label><input type="color" id="t_accentSecondary" /></div>
            <div class="field"><label>Màu chữ chính</label><input type="color" id="t_textPrimary" /></div>
            <div class="field"><label>Màu chữ phụ</label><input type="color" id="t_textMuted" /></div>
            <div class="field"><label>Lá cây thông (đậm)</label><input type="color" id="t_pineDark" /></div>
            <div class="field"><label>Lá cây thông (sáng)</label><input type="color" id="t_pineLight" /></div>
          </div>
        </div>
      </div>

      <!-- TAB 4: EFFECTS -->
      <div class="panel" id="panel-effects">
        <div class="card">
          <h2>Cây thông ASCII 3D, Hello Kitty &amp; Tuyết rơi</h2>
          <div class="grid-2">
            <div class="toggle-row">
              <div class="t-text"><strong>Hiện hiệu ứng rơi (tuyết/lấp lánh/cánh hoa)</strong></div>
              <label class="switch"><input type="checkbox" id="e_showSnow"><span class="slider"></span></label>
            </div>
            <div class="field">
              <label for="e_snowStyle">Kiểu hạt rơi</label>
              <select id="e_snowStyle">
                <option value="mixed">Kết hợp tuyết, sao lấp lánh &amp; cánh hoa</option>
                <option value="snow">Chỉ bông tuyết trắng</option>
                <option value="sparkle">Chỉ sao vàng lấp lánh</option>
                <option value="petal">Chỉ cánh hoa hồng phấn</option>
              </select>
            </div>
            <div class="field">
              <label for="e_snowCount">Mật độ hạt: <span id="lbl_snowCount">55</span></label>
              <input type="range" id="e_snowCount" min="10" max="140" step="5" />
            </div>
            <div class="field">
              <label for="e_snowSpeed">Tốc độ rơi: <span id="lbl_snowSpeed">0.75</span></label>
              <input type="range" id="e_snowSpeed" min="0.2" max="2.0" step="0.05" />
            </div>
            <div class="toggle-row">
              <div class="t-text"><strong>Hiện cây thông ASCII 3D</strong></div>
              <label class="switch"><input type="checkbox" id="e_showTree"><span class="slider"></span></label>
            </div>
            <div class="toggle-row">
              <div class="t-text"><strong>Nhấp nháy đèn trên cây</strong></div>
              <label class="switch"><input type="checkbox" id="e_treeSparkle"><span class="slider"></span></label>
            </div>
            <div class="field">
              <label for="e_treeRotateSpeed">Tốc độ xoay cây: <span id="lbl_treeRot">0.45</span></label>
              <input type="range" id="e_treeRotateSpeed" min="0" max="1.6" step="0.05" />
            </div>
            <div class="field">
              <label for="e_treeScale">Tỉ lệ cây thông: <span id="lbl_treeScale">1.0</span></label>
              <input type="range" id="e_treeScale" min="0.7" max="1.35" step="0.05" />
            </div>
            <div class="toggle-row">
              <div class="t-text"><strong>Hiện nhân vật Hello Kitty ASCII</strong></div>
              <label class="switch"><input type="checkbox" id="e_showKitty"><span class="slider"></span></label>
            </div>
            <div class="toggle-row">
              <div class="t-text"><strong>Hiệu ứng hộp quà nhún nhẹ</strong></div>
              <label class="switch"><input type="checkbox" id="e_giftBounce"><span class="slider"></span></label>
            </div>
            <div class="field">
              <label for="e_kittyScale">Cỡ Hello Kitty: <span id="lbl_kittyScale">1.0</span></label>
              <input type="range" id="e_kittyScale" min="0.75" max="1.35" step="0.05" />
            </div>
            <div class="field">
              <label for="e_kittyBowColor">Màu nơ Hello Kitty</label>
              <input type="color" id="e_kittyBowColor" />
            </div>
          </div>
        </div>
      </div>

      <!-- TAB 5: GIFTS & MARKDOWN -->
      <div class="panel" id="panel-gifts">
        <div class="card">
          <div style="display:flex;align-items:center;justify-content:space-between;gap:12px;flex-wrap:wrap;margin-bottom:12px;">
            <div>
              <h2 style="margin:0;">Danh sách hộp quà &amp; nội dung thư (Markdown)</h2>
              <p class="desc" style="margin:4px 0 0;">Thêm, sửa, xóa, sắp xếp và viết thư bằng Markdown kèm xem trước trực tiếp.</p>
            </div>
            <button type="button" id="btnAddGift" class="primary">+ Thêm hộp quà</button>
          </div>
          <div id="giftsList" style="display:flex;flex-direction:column;gap:14px;"></div>
        </div>
      </div>

      <!-- TAB 6: EXPORT & BACKUP -->
      <div class="panel" id="panel-export">
        <div class="card">
          <h2>Xuất cấu hình lên GitHub Pages</h2>
          <div class="note-box" style="margin-bottom:14px;">
            <strong>Quan trọng:</strong> Nút <em>Lưu xem trước</em> chỉ lưu trên trình duyệt máy bạn (<code>localStorage</code>).
            Để mọi thay đổi hiện ra cho người nhận trên <strong>chucbongdangxinh.live</strong>, hãy:
            <ol style="margin:6px 0 0;padding-left:20px;">
              <li>Bấm <strong>Tải gifts_config.js</strong> và lưu đè vào thư mục <code>data/gifts_config.js</code>.</li>
              <li>Nếu có ảnh hoặc file MP3 riêng, chép vào thư mục <code>assets/</code>.</li>
              <li>Chạy lại <code>bash deploy.sh</code> (hoặc <code>git add . && git commit -m "update" && git push</code>).</li>
            </ol>
          </div>
          <div style="display:flex;gap:8px;flex-wrap:wrap;margin-bottom:14px;">
            <button type="button" id="btnDownloadJs2" class="ok">⬇ Tải data/gifts_config.js</button>
            <button type="button" id="btnCopyJs2">📋 Sao chép mã JS</button>
            <button type="button" id="btnExportJson">🗂 Xuất backup .json</button>
            <label class="btn-link" style="cursor:pointer;">📥 Nhập backup .json <input type="file" id="importJsonInput" accept=".json" hidden></label>
            <button type="button" id="btnResetDefault" class="danger">↺ Khôi phục mặc định</button>
          </div>
          <label style="font-size:0.82rem;font-weight:600;display:block;margin-bottom:6px;">Xem trước nội dung <code>data/gifts_config.js</code></label>
          <textarea class="code-out" id="jsOutputPreview" readonly></textarea>
        </div>
      </div>
    </section>
  </main>

  <audio id="previewAudio" loop></audio>
  <div class="toast" id="toast"></div>
  <script src="data/gifts_config.js"></script>
  <script>
  (() => {
    "use strict";
    const LS_KEY = "chucbongdangxinh_config_v2";

    const THEME_PRESETS = [
      { id: "ivory-gold", name: "Kem Vàng Giáng Sinh", bgTop: "#fffdf9", bgBottom: "#f2e7d8", surface: "#fffcf7", surfaceAlt: "#f6efe4", border: "#e5d7c3", textPrimary: "#2e2520", textMuted: "#7a6b60", accent: "#b88635", accentSecondary: "#be4250", pineDark: "#1f5f42", pineLight: "#3b8a64", snowColor: "#e6c38d" },
      { id: "blush-milk", name: "Hồng Phấn Sữa", bgTop: "#fffafc", bgBottom: "#f8e7ec", surface: "#ffffff", surfaceAlt: "#fcf1f4", border: "#eed6de", textPrimary: "#35242a", textMuted: "#866872", accent: "#c7687f", accentSecondary: "#d89c4e", pineDark: "#2b6b56", pineLight: "#4c967d", snowColor: "#eab8c6" },
      { id: "snow-pearl", name: "Tuyết Sáng Tối Giản", bgTop: "#fbfdff", bgBottom: "#eaf1f6", surface: "#ffffff", surfaceAlt: "#f2f6fa", border: "#d8e3ec", textPrimary: "#1f2b36", textMuted: "#607080", accent: "#b08238", accentSecondary: "#b84452", pineDark: "#1f594c", pineLight: "#3a8473", snowColor: "#c9daea" },
      { id: "vanilla-warm", name: "Vani Mật Ong", bgTop: "#fffcf5", bgBottom: "#efe3ce", surface: "#fffaf0", surfaceAlt: "#f5ebda", border: "#e2d1b3", textPrimary: "#302418", textMuted: "#7b6650", accent: "#b57428", accentSecondary: "#b83f44", pineDark: "#295e3a", pineLight: "#468658", snowColor: "#dfc08b" }
    ];

    const DEFAULT_CONFIG = {
      version: 2, updatedAt: new Date().toISOString(),
      site: { pageTitle: "Chúc Bông Đáng Xinh • Giáng Sinh 2026", heroTitle: "Giáng Sinh An Lành", heroSubtitle: "Chọn một hộp quà nhỏ anh dành riêng cho em", showHeroTitle: true, showHeroSubtitle: true, showSmallCaption: false, smallCaptionText: "Gửi tặng em • Giáng sinh 2026", showSettingsShortcut: false },
      theme: { preset: "ivory-gold", ...THEME_PRESETS[0], headingFont: "Playfair Display", bodyFont: "Be Vietnam Pro", monoFont: "JetBrains Mono" },
      effects: { showSnow: true, snowCount: 55, snowSpeed: 0.75, snowStyle: "mixed", showTree: true, treeRotateSpeed: 0.45, treeScale: 1.0, treeSparkle: true, showKitty: true, kittyScale: 1.0, kittyBowColor: "#d1495b", giftBounce: true },
      ui: { showMusicButton: false, showReplayButton: false, closeOnBackdrop: true, closeOnEsc: true, openAnimation: "spring" },
      footer: { showFooter: true, showDate: true, dateText: "24 • 12 • 2026", showSignature: true, signPrefix: "Yêu em,", signName: "Anh", showPagination: true, showNavButtons: true, pageFormat: "{current}/{total}" },
      music: { enabled: true, mode: "preset", autoplayOnInteract: true, loop: true, volume: 0.42, fadeInSeconds: 2.0, presetId: "we_wish", instrument: "music_box", bpm: 112, reverb: 0.35, customUrl: "", customStartAt: 0, fallbackToPreset: true },
      gifts: []
    };

    function deepMerge(target, source) {
      if (!source || typeof source !== "object") return structuredClone(target);
      const out = Array.isArray(target) ? target.slice() : { ...target };
      for (const k of Object.keys(source)) {
        const sv = source[k];
        if (sv && typeof sv === "object" && !Array.isArray(sv) && target[k] && typeof target[k] === "object" && !Array.isArray(target[k])) out[k] = deepMerge(target[k], sv);
        else if (sv !== undefined) out[k] = Array.isArray(sv) ? structuredClone(sv) : sv;
      }
      return out;
    }

    let cfg = window.GIFTS_CONFIG ? deepMerge(DEFAULT_CONFIG, window.GIFTS_CONFIG) : structuredClone(DEFAULT_CONFIG);
    try {
      const saved = localStorage.getItem(LS_KEY);
      if (saved) cfg = deepMerge(cfg, JSON.parse(saved));
    } catch (_) {}

    function toast(msg) {
      const el = document.getElementById("toast");
      el.textContent = msg;
      el.classList.add("show");
      clearTimeout(toast._t);
      toast._t = setTimeout(() => el.classList.remove("show"), 2600);
    }

    function escHtml(s) {
      return String(s ?? "").replace(/&/g,"&amp;").replace(/</g,"&lt;").replace(/>/g,"&gt;").replace(/"/g,"&quot;");
    }

    function renderMdMini(md) {
      return String(md || "").split(/\r?\n/).map(line => {
        let s = escHtml(line);
        s = s.replace(/\*\*([^*]+)\*\*/g,"<strong>$1</strong>").replace(/\*([^*]+)\*/g,"<em>$1</em>");
        if (/^###\s/.test(s)) return `<h4 style="margin:6px 0">${s.slice(4)}</h4>`;
        if (/^##\s/.test(s)) return `<h3 style="margin:6px 0">${s.slice(3)}</h3>`;
        if (/^#\s/.test(s)) return `<h2 style="margin:6px 0">${s.slice(2)}</h2>`;
        if (/^>\s?/.test(s)) return `<blockquote style="margin:6px 0;padding:4px 10px;border-left:3px solid #b88635;background:#f5ede0">${s.replace(/^>\s?/,"")}</blockquote>`;
        if (/^[-*]\s+/.test(s)) return `<div>• ${s.replace(/^[-*]\s+/,"")}</div>`;
        if (!s.trim()) return `<div style="height:8px"></div>`;
        return `<p style="margin:0 0 6px">${s}</p>`;
      }).join("");
    }

    /* Tabs */
    document.querySelectorAll(".tab-btn").forEach(btn => {
      btn.addEventListener("click", () => {
        document.querySelectorAll(".tab-btn").forEach(b => b.classList.remove("active"));
        document.querySelectorAll(".panel").forEach(p => p.classList.remove("active"));
        btn.classList.add("active");
        document.getElementById("panel-" + btn.dataset.tab).classList.add("active");
        if (btn.dataset.tab === "export") updateJsPreview();
      });
    });

    /* Binding helper */
    const bindings = [
      ["f_showFooter", () => cfg.footer.showFooter, v => cfg.footer.showFooter = v, "chk"],
      ["f_showDate", () => cfg.footer.showDate, v => cfg.footer.showDate = v, "chk"],
      ["f_showSignature", () => cfg.footer.showSignature, v => cfg.footer.showSignature = v, "chk"],
      ["f_showNavButtons", () => cfg.footer.showNavButtons, v => cfg.footer.showNavButtons = v, "chk"],
      ["f_dateText", () => cfg.footer.dateText, v => cfg.footer.dateText = v],
      ["f_signPrefix", () => cfg.footer.signPrefix, v => cfg.footer.signPrefix = v],
      ["f_signName", () => cfg.footer.signName, v => cfg.footer.signName = v],
      ["f_pageFormat", () => cfg.footer.showPagination ? cfg.footer.pageFormat : "hidden", v => { cfg.footer.showPagination = v !== "hidden"; if (v !== "hidden") cfg.footer.pageFormat = v; }],
      ["ui_openAnimation", () => cfg.ui.openAnimation, v => cfg.ui.openAnimation = v],
      ["s_showSmallCaption", () => cfg.site.showSmallCaption, v => cfg.site.showSmallCaption = v, "chk"],
      ["s_smallCaptionText", () => cfg.site.smallCaptionText, v => cfg.site.smallCaptionText = v],
      ["ui_showMusicButton", () => cfg.ui.showMusicButton, v => cfg.ui.showMusicButton = v, "chk"],
      ["ui_showReplayButton", () => cfg.ui.showReplayButton, v => cfg.ui.showReplayButton = v, "chk"],
      ["s_showSettingsShortcut", () => cfg.site.showSettingsShortcut, v => cfg.site.showSettingsShortcut = v, "chk"],
      ["ui_closeOnBackdrop", () => cfg.ui.closeOnBackdrop, v => cfg.ui.closeOnBackdrop = v, "chk"],
      ["m_enabled", () => cfg.music.enabled, v => cfg.music.enabled = v, "chk"],
      ["m_autoplayOnInteract", () => cfg.music.autoplayOnInteract, v => cfg.music.autoplayOnInteract = v, "chk"],
      ["m_loop", () => cfg.music.loop, v => cfg.music.loop = v, "chk"],
      ["m_fallbackToPreset", () => cfg.music.fallbackToPreset, v => cfg.music.fallbackToPreset = v, "chk"],
      ["m_mode", () => cfg.music.mode, v => cfg.music.mode = v],
      ["m_volume", () => cfg.music.volume, v => cfg.music.volume = Number(v), "num"],
      ["m_presetId", () => cfg.music.presetId, v => cfg.music.presetId = v],
      ["m_instrument", () => cfg.music.instrument, v => cfg.music.instrument = v],
      ["m_bpm", () => cfg.music.bpm, v => cfg.music.bpm = Number(v), "num"],
      ["m_reverb", () => cfg.music.reverb, v => cfg.music.reverb = Number(v), "num"],
      ["m_customUrl", () => cfg.music.customUrl, v => cfg.music.customUrl = v],
      ["m_customStartAt", () => cfg.music.customStartAt, v => cfg.music.customStartAt = Number(v), "num"],
      ["m_fadeInSeconds", () => cfg.music.fadeInSeconds, v => cfg.music.fadeInSeconds = Number(v), "num"],
      ["s_pageTitle", () => cfg.site.pageTitle, v => cfg.site.pageTitle = v],
      ["s_heroTitle", () => cfg.site.heroTitle, v => cfg.site.heroTitle = v],
      ["s_heroSubtitle", () => cfg.site.heroSubtitle, v => cfg.site.heroSubtitle = v],
      ["s_showHeroTitle", () => cfg.site.showHeroTitle, v => cfg.site.showHeroTitle = v, "chk"],
      ["s_showHeroSubtitle", () => cfg.site.showHeroSubtitle, v => cfg.site.showHeroSubtitle = v, "chk"],
      ["t_headingFont", () => cfg.theme.headingFont, v => cfg.theme.headingFont = v],
      ["t_bodyFont", () => cfg.theme.bodyFont, v => cfg.theme.bodyFont = v],
      ["t_bgTop", () => cfg.theme.bgTop, v => cfg.theme.bgTop = v],
      ["t_bgBottom", () => cfg.theme.bgBottom, v => cfg.theme.bgBottom = v],
      ["t_surface", () => cfg.theme.surface, v => cfg.theme.surface = v],
      ["t_accent", () => cfg.theme.accent, v => cfg.theme.accent = v],
      ["t_accentSecondary", () => cfg.theme.accentSecondary, v => cfg.theme.accentSecondary = v],
      ["t_textPrimary", () => cfg.theme.textPrimary, v => cfg.theme.textPrimary = v],
      ["t_textMuted", () => cfg.theme.textMuted, v => cfg.theme.textMuted = v],
      ["t_pineDark", () => cfg.theme.pineDark, v => cfg.theme.pineDark = v],
      ["t_pineLight", () => cfg.theme.pineLight, v => cfg.theme.pineLight = v],
      ["e_showSnow", () => cfg.effects.showSnow, v => cfg.effects.showSnow = v, "chk"],
      ["e_snowStyle", () => cfg.effects.snowStyle, v => cfg.effects.snowStyle = v],
      ["e_snowCount", () => cfg.effects.snowCount, v => cfg.effects.snowCount = Number(v), "num"],
      ["e_snowSpeed", () => cfg.effects.snowSpeed, v => cfg.effects.snowSpeed = Number(v), "num"],
      ["e_showTree", () => cfg.effects.showTree, v => cfg.effects.showTree = v, "chk"],
      ["e_treeSparkle", () => cfg.effects.treeSparkle, v => cfg.effects.treeSparkle = v, "chk"],
      ["e_treeRotateSpeed", () => cfg.effects.treeRotateSpeed, v => cfg.effects.treeRotateSpeed = Number(v), "num"],
      ["e_treeScale", () => cfg.effects.treeScale, v => cfg.effects.treeScale = Number(v), "num"],
      ["e_showKitty", () => cfg.effects.showKitty, v => cfg.effects.showKitty = v, "chk"],
      ["e_giftBounce", () => cfg.effects.giftBounce, v => cfg.effects.giftBounce = v, "chk"],
      ["e_kittyScale", () => cfg.effects.kittyScale, v => cfg.effects.kittyScale = Number(v), "num"],
      ["e_kittyBowColor", () => cfg.effects.kittyBowColor, v => cfg.effects.kittyBowColor = v]
    ];

    function syncFormFromCfg() {
      for (const [id, get, , type] of bindings) {
        const el = document.getElementById(id);
        if (!el) continue;
        if (type === "chk") el.checked = Boolean(get());
        else el.value = get() ?? "";
      }
      refreshDynamicLabels();
      refreshFooterPreview();
      refreshMusicVisibility();
      renderPresets();
    }

    for (const [id, , set, type] of bindings) {
      const el = document.getElementById(id);
      if (!el) continue;
      el.addEventListener("input", () => {
        set(type === "chk" ? el.checked : el.value);
        refreshDynamicLabels();
        refreshFooterPreview();
        refreshMusicVisibility();
      });
      el.addEventListener("change", () => {
        set(type === "chk" ? el.checked : el.value);
        refreshDynamicLabels();
        refreshFooterPreview();
        refreshMusicVisibility();
      });
    }

    function refreshDynamicLabels() {
      document.getElementById("lbl_vol").textContent = Math.round(cfg.music.volume * 100) + "%";
      document.getElementById("lbl_bpm").textContent = String(cfg.music.bpm);
      document.getElementById("lbl_reverb").textContent = Math.round(cfg.music.reverb * 100) + "%";
      document.getElementById("lbl_fade").textContent = Number(cfg.music.fadeInSeconds).toFixed(1) + "s";
      document.getElementById("lbl_snowCount").textContent = String(cfg.effects.snowCount);
      document.getElementById("lbl_snowSpeed").textContent = Number(cfg.effects.snowSpeed).toFixed(2);
      document.getElementById("lbl_treeRot").textContent = Number(cfg.effects.treeRotateSpeed).toFixed(2);
      document.getElementById("lbl_treeScale").textContent = Number(cfg.effects.treeScale).toFixed(2);
      document.getElementById("lbl_kittyScale").textContent = Number(cfg.effects.kittyScale).toFixed(2);
    }

    function refreshMusicVisibility() {
      document.getElementById("presetMusicFields").style.display = cfg.music.mode === "preset" ? "" : "none";
      document.getElementById("customMusicFields").style.display = cfg.music.mode === "custom" ? "" : "none";
    }

    function refreshFooterPreview() {
      const f = cfg.footer;
      const box = document.getElementById("footerPreviewBox");
      box.style.opacity = f.showFooter ? "1" : "0.35";
      document.getElementById("fpDate").style.display = f.showDate ? "" : "none";
      document.getElementById("fpDate").textContent = f.dateText || "";
      document.getElementById("fpSign").style.display = f.showSignature ? "" : "none";
      document.getElementById("fpPrefix").textContent = f.signPrefix || "";
      document.getElementById("fpName").textContent = f.signName || "";
      document.getElementById("fpPrev").style.display = f.showNavButtons ? "" : "none";
      document.getElementById("fpNext").style.display = f.showNavButtons ? "" : "none";
      const total = Math.max(1, (cfg.gifts || []).length);
      document.getElementById("fpCount").style.display = f.showPagination ? "" : "none";
      document.getElementById("fpCount").textContent = (f.pageFormat || "{current}/{total}").replace("{current}", "1").replace("{total}", String(total));
      document.getElementById("fpName").style.color = cfg.theme.accent;
    }

    function renderPresets() {
      const grid = document.getElementById("presetGrid");
      grid.innerHTML = "";
      THEME_PRESETS.forEach(p => {
        const btn = document.createElement("button");
        btn.type = "button";
        btn.className = "preset-btn" + (cfg.theme.preset === p.id ? " selected" : "");
        btn.innerHTML = `
          <div class="swatches">
            <span class="swatch" style="background:${p.bgTop}"></span>
            <span class="swatch" style="background:${p.bgBottom}"></span>
            <span class="swatch" style="background:${p.accent}"></span>
            <span class="swatch" style="background:${p.accentSecondary}"></span>
            <span class="swatch" style="background:${p.pineDark}"></span>
          </div>
          <strong>${p.name}</strong>
        `;
        btn.addEventListener("click", () => {
          cfg.theme = { ...cfg.theme, ...p, preset: p.id };
          syncFormFromCfg();
          toast("Đã áp dụng bộ màu: " + p.name);
        });
        grid.appendChild(btn);
      });
    }

    /* Gifts Editor */
    function renderGiftsEditor() {
      const list = document.getElementById("giftsList");
      list.innerHTML = "";
      (cfg.gifts || []).forEach((g, idx) => {
        const wrap = document.createElement("div");
        wrap.className = "gift-item";
        wrap.innerHTML = `
          <div class="gift-item-head">
            <strong>Hộp quà #${idx + 1}: ${escHtml(g.label || "")}</strong>
            <div style="display:flex;gap:6px;">
              <button type="button" data-act="up" ${idx === 0 ? "disabled" : ""}>↑</button>
              <button type="button" data-act="down" ${idx === cfg.gifts.length - 1 ? "disabled" : ""}>↓</button>
              <button type="button" class="danger" data-act="del" ${cfg.gifts.length <= 1 ? "disabled" : ""}>Xóa</button>
            </div>
          </div>
          <div class="grid-3">
            <div class="field"><label>Nhãn hộp quà</label><input type="text" data-k="label" value="${escHtml(g.label || "")}"></div>
            <div class="field"><label>Màu hộp</label><input type="color" data-k="boxColor" value="${escHtml(g.boxColor || "#c84b58")}"></div>
            <div class="field"><label>Màu ruy băng</label><input type="color" data-k="ribbonColor" value="${escHtml(g.ribbonColor || "#e6c27a")}"></div>
          </div>
          <div class="grid-2">
            <div class="field"><label>Tiêu đề lá thư</label><input type="text" data-k="title" value="${escHtml(g.title || "")}"></div>
            <div class="field"><label>Ảnh đính kèm (ví dụ: assets/anh1.jpg)</label><input type="text" data-k="image" value="${escHtml(g.image || "")}" placeholder="assets/anh1.jpg"></div>
            <div class="field"><label>Chú thích ảnh</label><input type="text" data-k="imageCaption" value="${escHtml(g.imageCaption || "")}"></div>
            <div class="field"><label>Vị trí ảnh</label>
              <select data-k="imagePosition">
                <option value="top" ${g.imagePosition !== "bottom" ? "selected" : ""}>Ở trên nội dung thư</option>
                <option value="bottom" ${g.imagePosition === "bottom" ? "selected" : ""}>Ở dưới nội dung thư</option>
              </select>
            </div>
          </div>
          <div class="toggle-row">
            <div class="t-text"><strong>Ghi đè chân trang riêng cho thư này</strong><span>Bỏ chọn để dùng chung ngày/chữ ký ở Tab 1</span></div>
            <label class="switch"><input type="checkbox" data-k="overrideFooter" ${g.overrideFooter ? "checked" : ""}><span class="slider"></span></label>
          </div>
          <div class="grid-3 override-fields" style="display:${g.overrideFooter ? "grid" : "none"}">
            <div class="field"><label>Ngày riêng</label><input type="text" data-k="dateText" value="${escHtml(g.dateText || "")}" placeholder="24 • 12 • 2026"></div>
            <div class="field"><label>Lời kết riêng</label><input type="text" data-k="signPrefix" value="${escHtml(g.signPrefix || "")}" placeholder="Yêu em,"></div>
            <div class="field"><label>Tên riêng</label><input type="text" data-k="signName" value="${escHtml(g.signName || "")}" placeholder="Anh"></div>
          </div>
          <div>
            <div class="md-toolbar">
              <button type="button" data-md="**|in đậm|**"><b>B</b></button>
              <button type="button" data-md="*|in nghiêng|*"><i>I</i></button>
              <button type="button" data-md="> |trích dẫn|">&ldquo; Trích dẫn</button>
              <button type="button" data-md="- |dòng mới|">• Danh sách</button>
              <button type="button" data-md="__HR__">— Đường kẻ</button>
            </div>
            <div class="gift-md-split">
              <textarea data-k="markdown" placeholder="Viết thư bằng Markdown...">${escHtml(g.markdown || "")}</textarea>
              <div class="md-preview">${renderMdMini(g.markdown || "")}</div>
            </div>
          </div>
        `;

        wrap.querySelectorAll("[data-k]").forEach(inp => {
          const ev = inp.type === "checkbox" || inp.tagName === "SELECT" ? "change" : "input";
          inp.addEventListener(ev, () => {
            const k = inp.dataset.k;
            g[k] = inp.type === "checkbox" ? inp.checked : inp.value;
            if (k === "markdown") wrap.querySelector(".md-preview").innerHTML = renderMdMini(g.markdown);
            if (k === "overrideFooter") wrap.querySelector(".override-fields").style.display = g.overrideFooter ? "grid" : "none";
            if (k === "label") wrap.querySelector(".gift-item-head strong").textContent = `Hộp quà #${idx + 1}: ${g.label}`;
          });
        });

        wrap.querySelectorAll("[data-md]").forEach(b => {
          b.addEventListener("click", () => {
            const ta = wrap.querySelector('textarea[data-k="markdown"]');
            const parts = b.dataset.md.split("|");
            const start = ta.selectionStart, end = ta.selectionEnd;
            const sel = ta.value.slice(start, end) || (parts[1] || "");
            const ins = b.dataset.md === "__HR__" ? "\n---\n" : (parts.length === 3 ? parts[0] + sel + parts[2] : b.dataset.md);
            ta.setRangeText(ins, start, end, "end");
            g.markdown = ta.value;
            wrap.querySelector(".md-preview").innerHTML = renderMdMini(g.markdown);
            ta.focus();
          });
        });

        wrap.querySelector('[data-act="up"]').addEventListener("click", () => {
          if (idx > 0) { [cfg.gifts[idx-1], cfg.gifts[idx]] = [cfg.gifts[idx], cfg.gifts[idx-1]]; renderGiftsEditor(); refreshFooterPreview(); }
        });
        wrap.querySelector('[data-act="down"]').addEventListener("click", () => {
          if (idx < cfg.gifts.length - 1) { [cfg.gifts[idx+1], cfg.gifts[idx]] = [cfg.gifts[idx], cfg.gifts[idx+1]]; renderGiftsEditor(); refreshFooterPreview(); }
        });
        wrap.querySelector('[data-act="del"]').addEventListener("click", () => {
          if (cfg.gifts.length > 1) { cfg.gifts.splice(idx, 1); renderGiftsEditor(); refreshFooterPreview(); }
        });

        list.appendChild(wrap);
      });
    }

    document.getElementById("btnAddGift").addEventListener("click", () => {
      cfg.gifts.push({
        id: "gift-" + Date.now(),
        label: "Hộp quà " + (cfg.gifts.length + 1),
        boxColor: "#c84b58", ribbonColor: "#e6c27a",
        title: "Một lời chúc mới",
        image: "", imageCaption: "", imagePosition: "top",
        overrideFooter: false, dateText: "", signPrefix: "", signName: "",
        markdown: "Viết lời chúc của bạn tại đây..."
      });
      renderGiftsEditor();
      refreshFooterPreview();
    });

    /* Music Preview inside settings.html */
    const MELODIES = {
      we_wish: [[392,1],[523,1],[523,0.5],[587,0.5],[523,0.5],[494,0.5],[440,1],[440,1],[440,1],[587,1],[587,0.5],[659,0.5],[587,0.5],[523,0.5],[494,1],[392,1]],
      jingle_bells: [[659,1],[659,1],[659,2],[659,1],[659,1],[659,2],[659,1],[784,1],[523,1.5],[587,0.5],[659,3]],
      silent_night: [[392,1.5],[440,0.5],[392,1],[330,3],[392,1.5],[440,0.5],[392,1],[330,3]],
      soft_chimes: [[349,1],[440,1],[523,1],[698,1.5],[659,0.5],[523,1],[440,1],[392,1],[494,1],[587,1],[784,2]],
      winter_lullaby: [[523,1.5],[494,0.5],[440,1],[392,1],[330,2],[349,1],[440,1],[523,2]]
    };
    const previewAudio = document.getElementById("previewAudio");
    let pCtx = null, pTimer = null, pPlaying = false, localAudioBlobUrl = "";

    function stopPreviewMusic() {
      pPlaying = false;
      if (pTimer) { clearTimeout(pTimer); pTimer = null; }
      previewAudio.pause();
    }

    document.getElementById("m_localPick").addEventListener("change", (e) => {
      const file = e.target.files?.[0];
      if (!file) return;
      if (localAudioBlobUrl) URL.revokeObjectURL(localAudioBlobUrl);
      localAudioBlobUrl = URL.createObjectURL(file);
      cfg.music.mode = "custom";
      if (!cfg.music.customUrl) cfg.music.customUrl = "assets/" + file.name;
      syncFormFromCfg();
      toast("Đã nạp file nghe thử! Hãy chép " + file.name + " vào thư mục assets/ khi deploy.");
    });

    document.getElementById("btnPreviewMusic").addEventListener("click", () => {
      stopPreviewMusic();
      if (cfg.music.mode === "off") { toast("Bạn đang chọn chế độ tắt nhạc."); return; }
      if (cfg.music.mode === "custom") {
        const src = localAudioBlobUrl || cfg.music.customUrl;
        if (!src) { toast("Hãy nhập đường dẫn hoặc chọn file MP3 trước."); return; }
        previewAudio.src = src;
        previewAudio.volume = Math.max(0, Math.min(1, Number(cfg.music.volume || 0.42)));
        previewAudio.currentTime = Number(cfg.music.customStartAt || 0);
        previewAudio.play().catch(() => toast("Không phát được file nhạc — kiểm tra lại đường dẫn."));
        return;
      }
      const Ctx = window.AudioContext || window.webkitAudioContext;
      if (!pCtx) pCtx = new Ctx();
      if (pCtx.state === "suspended") pCtx.resume();
      pPlaying = true;
      const mel = MELODIES[cfg.music.presetId] || MELODIES.we_wish;
      const beatMs = 60000 / Math.max(50, Number(cfg.music.bpm || 112));
      let i = 0;
      const tick = () => {
        if (!pPlaying) return;
        const [f, b] = mel[i];
        if (f > 0) {
          const now = pCtx.currentTime;
          const o = pCtx.createOscillator(), g = pCtx.createGain();
          o.type = cfg.music.instrument === "harp" || cfg.music.instrument === "soft_piano" ? "triangle" : "sine";
          o.frequency.setValueAtTime(f, now);
          g.gain.setValueAtTime(0.0001, now);
          g.gain.linearRampToValueAtTime(0.24 * Math.max(0.05, Number(cfg.music.volume || 0.42)), now + 0.015);
          g.gain.exponentialRampToValueAtTime(0.0008, now + Math.max(0.45, (b * beatMs) / 600));
          o.connect(g); g.connect(pCtx.destination); o.start(now); o.stop(now + 1.4);
        }
        i = (i + 1) % mel.length;
        pTimer = setTimeout(tick, b * beatMs);
      };
      tick();
    });
    document.getElementById("btnStopPreviewMusic").addEventListener("click", stopPreviewMusic);

    /* Export / Save */
    function buildJsString() {
      cfg.updatedAt = new Date().toISOString();
      return "/* data/gifts_config.js — Xuất từ settings.html (v2) */\nwindow.GIFTS_CONFIG = " + JSON.stringify(cfg, null, 2) + ";\n";
    }
    function updateJsPreview() {
      document.getElementById("jsOutputPreview").value = buildJsString();
    }
    function downloadText(filename, content, mime) {
      const blob = new Blob([content], { type: mime });
      const a = document.createElement("a");
      a.href = URL.createObjectURL(blob);
      a.download = filename;
      a.click();
      setTimeout(() => URL.revokeObjectURL(a.href), 1500);
    }

    document.getElementById("btnSaveLocal").addEventListener("click", () => {
      cfg.updatedAt = new Date().toISOString();
      localStorage.setItem(LS_KEY, JSON.stringify(cfg));
      toast("Đã lưu xem trước! Mở index.html để kiểm tra ngay.");
    });
    const doDownload = () => {
      const js = buildJsString();
      localStorage.setItem(LS_KEY, JSON.stringify(cfg));
      downloadText("gifts_config.js", js, "application/javascript;charset=utf-8");
      updateJsPreview();
      toast("Đã tải gifts_config.js! Chép đè vào thư mục data/ nhé.");
    };
    const doCopy = () => {
      const js = buildJsString();
      navigator.clipboard?.writeText(js).then(() => toast("Đã sao chép mã gifts_config.js!")).catch(() => { updateJsPreview(); toast("Hãy copy trong tab Xuất & Sao lưu."); });
    };
    document.getElementById("btnDownloadJs").addEventListener("click", doDownload);
    document.getElementById("btnDownloadJs2").addEventListener("click", doDownload);
    document.getElementById("btnCopyJs").addEventListener("click", doCopy);
    document.getElementById("btnCopyJs2").addEventListener("click", doCopy);
    document.getElementById("btnExportJson").addEventListener("click", () => {
      downloadText("chucbongdangxinh_backup.json", JSON.stringify(cfg, null, 2), "application/json;charset=utf-8");
    });
    document.getElementById("importJsonInput").addEventListener("change", (e) => {
      const f = e.target.files?.[0];
      if (!f) return;
      const r = new FileReader();
      r.onload = () => {
        try {
          const parsed = JSON.parse(String(r.result));
          cfg = deepMerge(DEFAULT_CONFIG, parsed);
          syncFormFromCfg();
          renderGiftsEditor();
          updateJsPreview();
          toast("Đã nhập file backup thành công!");
        } catch (err) { toast("File JSON không hợp lệ."); }
      };
      r.readAsText(f);
    });
    document.getElementById("btnResetDefault").addEventListener("click", () => {
      if (!confirm("Khôi phục toàn bộ cài đặt về mặc định?")) return;
      localStorage.removeItem(LS_KEY);
      cfg = window.GIFTS_CONFIG ? deepMerge(DEFAULT_CONFIG, window.GIFTS_CONFIG) : structuredClone(DEFAULT_CONFIG);
      syncFormFromCfg();
      renderGiftsEditor();
      updateJsPreview();
      toast("Đã khôi phục mặc định.");
    });

    syncFormFromCfg();
    renderGiftsEditor();
  })();
  </script>
</body>
</html>

__SETTINGS_HTML_EOF__
  echo "[OK] Đã tạo/cập nhật trang cài đặt settings.html."
}

if [[ "$MODE" == "--only-deploy" ]]; then
  write_deploy_sh
  exit 0
fi

if [[ "$MODE" == "ask" ]]; then
  if [[ -f "index.html" ]]; then
    echo "Phát hiện dự án đã có file index.html sẵn."
    echo "Chọn chế độ cập nhật:"
    echo "  1) Cài bộ giao diện Tông Sáng v2 ĐẦY ĐỦ (Khuyên dùng — backup bản cũ & giữ nội dung thư cũ)"
    echo "  2) Chỉ VÁ NHẸ file index.html cũ (xóa chữ nhỏ + ẩn 2 nút + thêm CSS sáng) & cập nhật settings.html/deploy.sh"
    echo "  3) Chỉ tạo lại file deploy.sh"
    read -r -p "Nhập lựa chọn [1/2/3] (mặc định 1): " CHOICE || CHOICE="1"
    case "${CHOICE:-1}" in
      1) MODE="--full" ;;
      2) MODE="--patch" ;;
      3) write_deploy_sh; exit 0 ;;
      *) MODE="--full" ;;
    esac
  else
    MODE="--full"
  fi
fi

mkdir -p data assets

TMP_CFG="$(mktemp)"
trap 'rm -f "$TMP_CFG"' EXIT
cat <<'__GIFTS_CONFIG_EOF__' > "$TMP_CFG"
/* data/gifts_config.js — Cấu hình chucbongdangxinh.live (v2) */
window.GIFTS_CONFIG = {
  "version": 2,
  "updatedAt": "2026-12-24T00:00:00.000Z",
  "site": {
    "pageTitle": "Chúc Bông Đáng Xinh • Giáng Sinh 2026",
    "heroTitle": "Giáng Sinh An Lành",
    "heroSubtitle": "Chọn một hộp quà nhỏ anh dành riêng cho em",
    "showHeroTitle": true,
    "showHeroSubtitle": true,
    "showSmallCaption": false,
    "smallCaptionText": "Gửi tặng em • Giáng sinh 2026",
    "showSettingsShortcut": false
  },
  "theme": {
    "preset": "ivory-gold",
    "bgTop": "#fffdf9",
    "bgBottom": "#f2e7d8",
    "surface": "#fffcf7",
    "surfaceAlt": "#f6efe4",
    "border": "#e5d7c3",
    "textPrimary": "#2e2520",
    "textMuted": "#7a6b60",
    "accent": "#b88635",
    "accentSecondary": "#be4250",
    "pineDark": "#1f5f42",
    "pineLight": "#3b8a64",
    "snowColor": "#e6c38d",
    "headingFont": "Playfair Display",
    "bodyFont": "Be Vietnam Pro",
    "monoFont": "JetBrains Mono"
  },
  "effects": {
    "showSnow": true,
    "snowCount": 55,
    "snowSpeed": 0.75,
    "snowStyle": "mixed",
    "showTree": true,
    "treeRotateSpeed": 0.45,
    "treeScale": 1.0,
    "treeSparkle": true,
    "showKitty": true,
    "kittyScale": 1.0,
    "kittyBowColor": "#d1495b",
    "giftBounce": true
  },
  "ui": {
    "showMusicButton": false,
    "showReplayButton": false,
    "closeOnBackdrop": true,
    "closeOnEsc": true,
    "openAnimation": "spring"
  },
  "footer": {
    "showFooter": true,
    "showDate": true,
    "dateText": "24 • 12 • 2026",
    "showSignature": true,
    "signPrefix": "Yêu em,",
    "signName": "Anh",
    "showPagination": true,
    "showNavButtons": true,
    "pageFormat": "{current}/{total}"
  },
  "music": {
    "enabled": true,
    "mode": "preset",
    "autoplayOnInteract": true,
    "loop": true,
    "volume": 0.42,
    "fadeInSeconds": 2.0,
    "presetId": "we_wish",
    "instrument": "music_box",
    "bpm": 112,
    "reverb": 0.35,
    "customUrl": "",
    "customStartAt": 0,
    "fallbackToPreset": true
  },
  "gifts": [
    {
      "id": "gift-1",
      "label": "Hộp quà 1",
      "boxColor": "#c84b58",
      "ribbonColor": "#e6c27a",
      "title": "Mùa đông ấm áp gửi em",
      "image": "",
      "imageCaption": "",
      "imagePosition": "top",
      "overrideFooter": false,
      "dateText": "",
      "signPrefix": "",
      "signName": "",
      "markdown": "Chúc em một mùa **Giáng sinh 2026** thật bình an, ấm áp và tràn đầy tiếng cười.\n\nCảm ơn em vì đã luôn ở bên, biến những ngày bình thường nhất cũng trở nên đáng nhớ."
    },
    {
      "id": "gift-2",
      "label": "Hộp quà 2",
      "boxColor": "#2d7052",
      "ribbonColor": "#efd39c",
      "title": "Điều ước nho nhỏ",
      "image": "",
      "imageCaption": "",
      "imagePosition": "top",
      "overrideFooter": false,
      "dateText": "",
      "signPrefix": "",
      "signName": "",
      "markdown": "Năm mới sắp đến rồi, anh chúc mọi dự định và ước mơ của em đều nhẹ nhàng thành hiện thực:\n\n- Luôn vui vẻ và khỏe mạnh\n- Tự tin trên con đường mình đã chọn\n- Và luôn có anh ở bên cạnh cổ vũ"
    },
    {
      "id": "gift-3",
      "label": "Hộp quà 3",
      "boxColor": "#d39b52",
      "ribbonColor": "#fff8ed",
      "title": "Gửi thương nhớ",
      "image": "",
      "imageCaption": "",
      "imagePosition": "top",
      "overrideFooter": false,
      "dateText": "",
      "signPrefix": "",
      "signName": "",
      "markdown": "> \"Có những món quà chẳng nằm trong giấy gói — chỉ là một lời chúc chân thành đúng lúc.\"\n\nHẹn em một buổi đi chơi thật vui nhé!"
    }
  ]
};

__GIFTS_CONFIG_EOF__

if [[ "$MODE" == "--full" ]]; then
  echo ">>> Đang cài đặt bộ giao diện Tông Sáng v2 đầy đủ..."
  backup_file "index.html"
  backup_file "settings.html"
  backup_file "data/gifts_config.js"

  if [[ -f "data/gifts_config.js" ]] && command -v python3 >/dev/null 2>&1; then
    python3 - "$TMP_CFG" <<'__MIGRATE_PY_EOF__'
import json, re, sys, pathlib

def strip_js_comments(s: str) -> str:
    pattern = re.compile(r'("(?:\\.|[^"\\])*"|\'(?:\\.|[^\'\\])*\'|`(?:\\.|[^`\\])*`)|//[^\n]*|/\*.*?\*/', re.S)
    return pattern.sub(lambda m: m.group(1) if m.group(1) is not None else "", s)

def load_js_object(path: pathlib.Path):
    text = path.read_text(encoding="utf-8", errors="ignore")
    m = re.search(r"(?:window\.)?GIFTS_CONFIG\s*=\s*(\{.*\})\s*;?", text, flags=re.S)
    if not m:
        return None
    raw = strip_js_comments(m.group(1))
    try:
        return json.loads(raw)
    except Exception:
        pass
    cleaned = re.sub(r",\s*([}\]])", r"\1", raw)
    cleaned = re.sub(r'([{\[,]\s*)([A-Za-z_][A-Za-z0-9_]*)\s*:', r'\1"\2":', cleaned)
    try:
        return json.loads(cleaned)
    except Exception:
        return None

config_path = pathlib.Path("data/gifts_config.js")
new_path = pathlib.Path(sys.argv[1])
new_cfg = load_js_object(new_path)
if new_cfg is None:
    print("[LỖI] Không đọc được cấu hình mẫu v2.")
    sys.exit(1)

if not config_path.exists():
    config_path.write_text(new_path.read_text(encoding="utf-8"), encoding="utf-8")
    sys.exit(0)

old = load_js_object(config_path)
if old is None:
    print("[LƯU Ý] File data/gifts_config.js cũ dùng cú pháp JS đặc biệt → tạm nạp bản mẫu v2. Bản cũ đã lưu an toàn trong thư mục backup để bạn đối chiếu.")
    config_path.write_text(new_path.read_text(encoding="utf-8"), encoding="utf-8")
    sys.exit(0)

old_gifts = old.get("gifts") or old.get("letters") or old.get("cards")
if isinstance(old_gifts, list) and old_gifts:
    migrated = []
    default_colors = ["#c84b58", "#2d7052", "#d39b52"]
    for idx, g in enumerate(old_gifts):
        if not isinstance(g, dict):
            continue
        migrated.append({
            "id": g.get("id") or f"gift-{idx+1}",
            "label": g.get("label") or g.get("boxLabel") or f"Hộp quà {idx+1}",
            "boxColor": g.get("boxColor") or default_colors[idx % 3],
            "ribbonColor": g.get("ribbonColor") or "#e6c27a",
            "title": g.get("title") or g.get("heading") or f"Thư {idx+1}",
            "image": g.get("image") or g.get("img") or "",
            "imageCaption": g.get("imageCaption") or g.get("caption") or "",
            "imagePosition": g.get("imagePosition") or "top",
            "overrideFooter": bool(g.get("overrideFooter", False)),
            "dateText": g.get("dateText") or "",
            "signPrefix": g.get("signPrefix") or "",
            "signName": g.get("signName") or "",
            "markdown": g.get("markdown") or g.get("content") or g.get("body") or g.get("text") or ""
        })
    if migrated:
        new_cfg["gifts"] = migrated
        print(f"[OK] Đã giữ nguyên & chuyển đổi {len(migrated)} lá thư từ data/gifts_config.js cũ sang v2!")

if isinstance(old.get("footer"), dict):
    for k in ("dateText", "signPrefix", "signName"):
        if old["footer"].get(k):
            new_cfg["footer"][k] = old["footer"][k]

out = "/* data/gifts_config.js — Đã nâng cấp lên v2 (giữ nguyên thư cũ) */\nwindow.GIFTS_CONFIG = " + json.dumps(new_cfg, ensure_ascii=False, indent=2) + ";\n"
config_path.write_text(out, encoding="utf-8")

__MIGRATE_PY_EOF__
  else
    cp "$TMP_CFG" data/gifts_config.js
  fi

  cat <<'__INDEX_HTML_EOF__' > index.html
<!DOCTYPE html>
<html lang="vi">
<head>
  <meta charset="UTF-8" />
  <meta name="viewport" content="width=device-width, initial-scale=1.0" />
  <title>Chúc Bông Đáng Xinh • Giáng Sinh 2026</title>
  <link rel="preconnect" href="https://fonts.googleapis.com">
  <link rel="preconnect" href="https://fonts.gstatic.com" crossorigin>
  <link href="https://fonts.googleapis.com/css2?family=Be+Vietnam+Pro:ital,wght@0,400;0,500;0,600;1,400&family=Cormorant+Garamond:ital,wght@0,500;0,600;1,500&family=Inter:wght@400;500;600&family=JetBrains+Mono:wght@400;500&family=Lora:ital,wght@0,500;0,600;1,400;1,500&family=Playfair+Display:ital,wght@0,500;0,600;0,700;1,400;1,500&family=Plus+Jakarta+Sans:wght@400;500;600&display=swap" rel="stylesheet">
  <style>
    :root {
      --bg-top: #fffdf9;
      --bg-bottom: #f2e7d8;
      --surface: #fffcf7;
      --surface-alt: #f6efe4;
      --border: #e5d7c3;
      --text-primary: #2e2520;
      --text-muted: #7a6b60;
      --accent: #b88635;
      --accent-secondary: #be4250;
      --pine-dark: #1f5f42;
      --pine-light: #3b8a64;
      --snow-color: #e6c38d;
      --kitty-bow: #d1495b;
      --font-heading: 'Playfair Display', Georgia, serif;
      --font-body: 'Be Vietnam Pro', system-ui, sans-serif;
      --font-mono: 'JetBrains Mono', ui-monospace, monospace;
      --shadow-card: 0 28px 65px rgba(72, 49, 25, 0.14), 0 4px 16px rgba(72, 49, 25, 0.06);
    }

    * { box-sizing: border-box; }

    html, body {
      margin: 0;
      padding: 0;
      min-height: 100%;
    }

    body {
      min-height: 100vh;
      font-family: var(--font-body);
      color: var(--text-primary);
      background:
        radial-gradient(ellipse at 20% 10%, rgba(255, 255, 255, 0.92) 0%, transparent 55%),
        radial-gradient(ellipse at 85% 20%, rgba(247, 224, 212, 0.45) 0%, transparent 52%),
        linear-gradient(175deg, var(--bg-top) 0%, var(--bg-bottom) 100%);
      overflow-x: hidden;
      display: flex;
      flex-direction: column;
      position: relative;
    }

    /* Subtle festive snow/sparkle canvas */
    #particleCanvas {
      position: fixed;
      inset: 0;
      width: 100%;
      height: 100%;
      pointer-events: none;
      z-index: 0;
    }

    .page-shell {
      position: relative;
      z-index: 1;
      flex: 1;
      display: flex;
      flex-direction: column;
      align-items: center;
      justify-content: center;
      padding: 36px 20px 32px;
      gap: 24px;
      max-width: 1080px;
      width: 100%;
      margin: 0 auto;
    }

    /* Hero header */
    .hero {
      text-align: center;
      max-width: 680px;
    }

    .hero-title {
      font-family: var(--font-heading);
      font-size: clamp(2rem, 4.8vw, 3.35rem);
      font-weight: 600;
      margin: 0 0 8px;
      letter-spacing: -0.015em;
      color: var(--text-primary);
      line-height: 1.15;
    }

    .hero-subtitle {
      margin: 0;
      font-size: clamp(0.95rem, 1.8vw, 1.08rem);
      color: var(--text-muted);
      line-height: 1.6;
    }

    /* Stage: Tree + Hello Kitty */
    .stage {
      width: 100%;
      display: flex;
      align-items: center;
      justify-content: center;
      gap: clamp(20px, 5vw, 56px);
      flex-wrap: wrap;
      padding: 8px 0;
    }

    .tree-frame {
      position: relative;
      padding: 18px 20px 14px;
      border-radius: 28px;
      background: color-mix(in srgb, var(--surface) 78%, transparent);
      border: 1px solid color-mix(in srgb, var(--border) 85%, transparent);
      box-shadow: 0 18px 46px rgba(84, 58, 30, 0.08), inset 0 1px 0 rgba(255, 255, 255, 0.9);
      backdrop-filter: blur(8px);
      display: flex;
      align-items: center;
      justify-content: center;
    }

    #treeCanvas {
      display: block;
      max-width: 100%;
    }

    .kitty-card {
      padding: 18px 24px 16px;
      border-radius: 24px;
      background: color-mix(in srgb, var(--surface) 84%, transparent);
      border: 1px solid color-mix(in srgb, var(--border) 90%, transparent);
      box-shadow: 0 16px 40px rgba(84, 58, 30, 0.07), inset 0 1px 0 rgba(255, 255, 255, 0.9);
      backdrop-filter: blur(8px);
      text-align: center;
      transform-origin: center;
      animation: gentleFloat 4.2s ease-in-out infinite;
    }

    .kitty-ascii {
      margin: 0;
      font-family: var(--font-mono);
      font-size: clamp(11px, 1.35vw, 13.5px);
      line-height: 1.25;
      color: var(--text-primary);
      white-space: pre;
      user-select: none;
    }

    .kitty-bow {
      color: var(--kitty-bow);
      font-weight: 700;
    }

    .kitty-nose {
      color: var(--accent);
      font-weight: 700;
    }

    .kitty-blush {
      color: #e48fa0;
      font-weight: 600;
    }

    @keyframes gentleFloat {
      0%, 100% { transform: translateY(0); }
      50% { transform: translateY(-6px); }
    }

    /* Gift boxes row */
    .gifts-grid {
      display: flex;
      flex-wrap: wrap;
      justify-content: center;
      gap: clamp(16px, 3vw, 28px);
      width: 100%;
      margin-top: 6px;
    }

    .gift-btn {
      appearance: none;
      border: 1px solid color-mix(in srgb, var(--border) 95%, transparent);
      background: color-mix(in srgb, var(--surface) 90%, transparent);
      border-radius: 22px;
      padding: 20px 22px 16px;
      min-width: 158px;
      max-width: 210px;
      flex: 1 1 158px;
      display: flex;
      flex-direction: column;
      align-items: center;
      gap: 12px;
      cursor: pointer;
      color: var(--text-primary);
      box-shadow: 0 12px 30px rgba(84, 58, 30, 0.08), inset 0 1px 0 rgba(255, 255, 255, 0.9);
      transition: transform 0.28s cubic-bezier(0.22, 1, 0.36, 1), box-shadow 0.28s ease, border-color 0.28s ease;
    }

    .gift-btn:hover {
      transform: translateY(-7px);
      border-color: color-mix(in srgb, var(--accent) 60%, var(--border));
      box-shadow: 0 20px 38px rgba(84, 58, 30, 0.14);
    }

    .gift-btn:active {
      transform: translateY(-2px) scale(0.98);
    }

    .gift-btn.is-bouncing {
      animation: giftBob 3.6s ease-in-out infinite;
    }

    .gift-btn:nth-child(2).is-bouncing { animation-delay: 0.45s; }
    .gift-btn:nth-child(3).is-bouncing { animation-delay: 0.9s; }
    .gift-btn:nth-child(4).is-bouncing { animation-delay: 1.35s; }

    @keyframes giftBob {
      0%, 100% { transform: translateY(0); }
      50% { transform: translateY(-4px); }
    }

    .gift-btn:hover .gift-lid {
      transform: translateY(-7px) rotate(-5deg);
    }

    .gift-icon {
      position: relative;
      width: 72px;
      height: 66px;
      display: flex;
      flex-direction: column;
      align-items: center;
      justify-content: flex-end;
    }

    .gift-bow {
      position: relative;
      width: 34px;
      height: 12px;
      margin-bottom: -2px;
      z-index: 3;
    }

    .gift-bow::before,
    .gift-bow::after {
      content: "";
      position: absolute;
      width: 17px;
      height: 12px;
      border: 3px solid var(--ribbon-color, #e6c27a);
      border-radius: 50% 50% 0 50%;
      background: color-mix(in srgb, var(--ribbon-color, #e6c27a) 30%, transparent);
    }

    .gift-bow::before {
      left: 0;
      transform: rotate(-18deg);
    }

    .gift-bow::after {
      right: 0;
      border-radius: 50% 50% 50% 0;
      transform: rotate(18deg);
    }

    .gift-lid {
      width: 72px;
      height: 16px;
      border-radius: 6px;
      background: color-mix(in srgb, var(--box-color, #c84b58) 92%, #000 8%);
      position: relative;
      z-index: 2;
      box-shadow: 0 3px 6px rgba(0, 0, 0, 0.12);
      transition: transform 0.28s cubic-bezier(0.22, 1, 0.36, 1);
    }

    .gift-lid::after {
      content: "";
      position: absolute;
      top: 0;
      bottom: 0;
      left: 50%;
      width: 12px;
      transform: translateX(-50%);
      background: var(--ribbon-color, #e6c27a);
    }

    .gift-body {
      width: 62px;
      height: 40px;
      border-radius: 0 0 8px 8px;
      background: var(--box-color, #c84b58);
      position: relative;
      box-shadow: inset 0 4px 8px rgba(0, 0, 0, 0.12);
    }

    .gift-body::after {
      content: "";
      position: absolute;
      top: 0;
      bottom: 0;
      left: 50%;
      width: 12px;
      transform: translateX(-50%);
      background: var(--ribbon-color, #e6c27a);
    }

    .gift-label {
      font-weight: 600;
      font-size: 0.95rem;
      letter-spacing: 0.01em;
      color: var(--text-primary);
    }

    .gift-hint {
      font-size: 0.78rem;
      color: var(--text-muted);
      margin-top: -8px;
    }

    /* Optional small page caption (OFF by default!) */
    .small-caption {
      position: relative;
      z-index: 1;
      text-align: center;
      padding: 12px 16px 20px;
      font-family: var(--font-heading);
      font-style: italic;
      font-size: 0.88rem;
      letter-spacing: 0.03em;
      color: color-mix(in srgb, var(--text-muted) 80%, transparent);
      border-top: 1px solid color-mix(in srgb, var(--border) 60%, transparent);
      background: color-mix(in srgb, var(--surface) 45%, transparent);
    }

    /* Optional floating controls (BOTH OFF by default!) */
    .floating-controls {
      position: fixed;
      right: 18px;
      bottom: 18px;
      display: flex;
      gap: 10px;
      z-index: 30;
    }

    .icon-circle-btn {
      width: 42px;
      height: 42px;
      border-radius: 999px;
      border: 1px solid var(--border);
      background: color-mix(in srgb, var(--surface) 92%, transparent);
      color: var(--text-primary);
      display: grid;
      place-items: center;
      cursor: pointer;
      box-shadow: 0 8px 20px rgba(72, 49, 25, 0.12);
      transition: transform 0.2s ease, border-color 0.2s ease, background 0.2s ease;
    }

    .icon-circle-btn:hover {
      transform: translateY(-2px);
      border-color: var(--accent);
      background: var(--surface);
    }

    .icon-circle-btn.is-muted {
      opacity: 0.6;
    }

    /* Letter Modal */
    .modal-backdrop {
      position: fixed;
      inset: 0;
      background: rgba(54, 41, 30, 0.34);
      backdrop-filter: blur(8px);
      -webkit-backdrop-filter: blur(8px);
      z-index: 100;
      display: flex;
      align-items: center;
      justify-content: center;
      padding: 20px;
      opacity: 0;
      pointer-events: none;
      transition: opacity 0.26s ease;
    }

    .modal-backdrop.is-open {
      opacity: 1;
      pointer-events: auto;
    }

    .letter-card {
      width: 100%;
      max-width: 580px;
      max-height: min(86vh, 760px);
      background: var(--surface);
      border: 1px solid var(--border);
      border-radius: 26px;
      box-shadow: var(--shadow-card);
      display: flex;
      flex-direction: column;
      overflow: hidden;
      position: relative;
      transform: translateY(18px) scale(0.96);
      opacity: 0;
      transition: transform 0.34s cubic-bezier(0.22, 1, 0.36, 1), opacity 0.28s ease;
    }

    .modal-backdrop.anim-fade .letter-card {
      transform: translateY(0) scale(1);
    }

    .modal-backdrop.anim-none .letter-card,
    .modal-backdrop.anim-none {
      transition: none !important;
    }

    .modal-backdrop.is-open .letter-card {
      transform: translateY(0) scale(1);
      opacity: 1;
    }

    .letter-close {
      position: absolute;
      top: 16px;
      right: 16px;
      width: 34px;
      height: 34px;
      border-radius: 999px;
      border: 1px solid var(--border);
      background: color-mix(in srgb, var(--surface-alt) 85%, transparent);
      color: var(--text-muted);
      cursor: pointer;
      display: grid;
      place-items: center;
      font-size: 18px;
      line-height: 1;
      transition: background 0.2s, color 0.2s, border-color 0.2s;
      z-index: 2;
    }

    .letter-close:hover {
      background: var(--surface-alt);
      color: var(--text-primary);
      border-color: var(--accent);
    }

    .letter-scroll {
      padding: 34px 32px 24px;
      overflow-y: auto;
      flex: 1;
    }

    .letter-title {
      font-family: var(--font-heading);
      font-size: clamp(1.45rem, 3vw, 1.9rem);
      font-weight: 600;
      color: var(--text-primary);
      margin: 0 36px 18px 0;
      line-height: 1.25;
    }

    .letter-photo-wrap {
      margin: 0 0 18px;
      padding: 10px 10px 12px;
      border-radius: 16px;
      background: #fff;
      border: 1px solid var(--border);
      box-shadow: 0 8px 22px rgba(72, 49, 25, 0.08);
      text-align: center;
    }

    .letter-photo-wrap.pos-bottom {
      margin: 20px 0 4px;
    }

    .letter-photo {
      display: block;
      width: 100%;
      max-height: 300px;
      object-fit: cover;
      border-radius: 10px;
    }

    .letter-photo-caption {
      margin-top: 8px;
      font-family: var(--font-heading);
      font-style: italic;
      font-size: 0.88rem;
      color: var(--text-muted);
    }

    .letter-content {
      font-size: 1rem;
      line-height: 1.75;
      color: color-mix(in srgb, var(--text-primary) 92%, transparent);
    }

    .letter-content p { margin: 0 0 14px; }
    .letter-content p:last-child { margin-bottom: 0; }
    .letter-content h1, .letter-content h2, .letter-content h3 {
      font-family: var(--font-heading);
      color: var(--text-primary);
      margin: 18px 0 8px;
      line-height: 1.3;
    }
    .letter-content blockquote {
      margin: 14px 0;
      padding: 12px 16px;
      border-left: 3px solid var(--accent);
      background: var(--surface-alt);
      border-radius: 0 12px 12px 0;
      font-style: italic;
      color: color-mix(in srgb, var(--text-primary) 88%, var(--text-muted));
    }
    .letter-content ul, .letter-content ol {
      margin: 8px 0 14px;
      padding-left: 22px;
    }
    .letter-content li { margin: 5px 0; }
    .letter-content hr {
      border: 0;
      border-top: 1px solid var(--border);
      margin: 18px 0;
    }
    .letter-content a {
      color: var(--accent-secondary);
      text-decoration: underline;
      text-underline-offset: 3px;
    }
    .letter-content code {
      font-family: var(--font-mono);
      font-size: 0.88em;
      background: var(--surface-alt);
      padding: 2px 6px;
      border-radius: 6px;
    }

    /* Card Footer — Matches editable layout of date + sign-off + < 1/3 > */
    .letter-footer {
      padding: 18px 32px 24px;
      border-top: 1px solid var(--border);
      background: color-mix(in srgb, var(--surface-alt) 45%, var(--surface));
      display: flex;
      align-items: center;
      justify-content: space-between;
      gap: 16px;
      flex-wrap: wrap;
    }

    .footer-meta {
      display: flex;
      flex-direction: column;
      gap: 3px;
    }

    .footer-date {
      font-family: var(--font-mono);
      font-size: 0.78rem;
      letter-spacing: 0.14em;
      color: var(--text-muted);
    }

    .footer-sign {
      font-family: var(--font-heading);
      font-size: 1.05rem;
      line-height: 1.3;
    }

    .footer-sign-prefix {
      font-style: italic;
      color: var(--text-muted);
      margin-right: 6px;
    }

    .footer-sign-name {
      font-weight: 700;
      color: var(--accent);
    }

    .footer-nav {
      display: flex;
      align-items: center;
      gap: 12px;
      margin-left: auto;
    }

    .nav-circle-btn {
      width: 36px;
      height: 36px;
      border-radius: 999px;
      border: 1px solid var(--border);
      background: var(--surface);
      color: var(--text-primary);
      display: grid;
      place-items: center;
      cursor: pointer;
      transition: transform 0.18s ease, border-color 0.18s ease, background 0.18s ease, opacity 0.18s ease;
    }

    .nav-circle-btn:hover:not(:disabled) {
      border-color: var(--accent);
      background: var(--surface-alt);
      transform: scale(1.06);
    }

    .nav-circle-btn:disabled {
      opacity: 0.35;
      cursor: not-allowed;
    }

    .page-counter {
      font-family: var(--font-mono);
      font-size: 0.82rem;
      color: var(--text-muted);
      min-width: 36px;
      text-align: center;
      letter-spacing: 0.04em;
    }

    .hidden { display: none !important; }

    @media (max-width: 600px) {
      .page-shell { padding: 26px 14px 26px; gap: 18px; }
      .letter-scroll { padding: 26px 20px 18px; }
      .letter-footer { padding: 16px 20px 20px; }
      .gift-btn { min-width: 132px; padding: 16px 14px 14px; }
    }
  </style>
</head>
<body>
  <canvas id="particleCanvas"></canvas>

  <main class="page-shell">
    <header class="hero" id="heroSection">
      <h1 class="hero-title" id="heroTitle"></h1>
      <p class="hero-subtitle" id="heroSubtitle"></p>
    </header>

    <section class="stage" id="stageSection">
      <div class="tree-frame" id="treeFrame">
        <canvas id="treeCanvas" width="320" height="330"></canvas>
      </div>
      <div class="kitty-card" id="kittyCard" aria-label="Hello Kitty ASCII">
        <pre class="kitty-ascii" id="kittyAscii"></pre>
      </div>
    </section>

    <section class="gifts-grid" id="giftsGrid" aria-label="Hộp quà Giáng sinh"></section>
  </main>

  <!-- Dòng chữ nhỏ (mặc định ẩn hoàn toàn khi showSmallCaption = false) -->
  <footer class="small-caption hidden" id="smallCaption"></footer>

  <!-- Hai nút góc phải (mặc định ẩn hoàn toàn khi showMusicButton / showReplayButton = false) -->
  <div class="floating-controls hidden" id="floatingControls">
    <button type="button" class="icon-circle-btn hidden" id="btnToggleMusic" title="Bật/Tắt nhạc nền" aria-label="Bật/Tắt nhạc nền">
      <svg width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round">
        <path d="M9 18V5l12-2v13"></path><circle cx="6" cy="18" r="3"></circle><circle cx="18" cy="16" r="3"></circle>
      </svg>
    </button>
    <button type="button" class="icon-circle-btn hidden" id="btnReplay" title="Phát lại hiệu ứng" aria-label="Phát lại hiệu ứng">
      <svg width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round">
        <path d="M3 12a9 9 0 1 0 3-6.7L3 8"></path><path d="M3 3v5h5"></path>
      </svg>
    </button>
    <a class="icon-circle-btn hidden" id="btnSettingsLink" href="settings.html" title="Cài đặt trang" aria-label="Cài đặt trang">
      <svg width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round">
        <circle cx="12" cy="12" r="3"></circle><path d="M19.4 15a1.65 1.65 0 0 0 .33 1.82l.06.06a2 2 0 1 1-2.83 2.83l-.06-.06a1.65 1.65 0 0 0-1.82-.33 1.65 1.65 0 0 0-1 1.51V21a2 2 0 0 1-4 0v-.09A1.65 1.65 0 0 0 9 19.4a1.65 1.65 0 0 0-1.82.33l-.06.06a2 2 0 1 1-2.83-2.83l.06-.06a1.65 1.65 0 0 0 .33-1.82 1.65 1.65 0 0 0-1.51-1H3a2 2 0 0 1 0-4h.09A1.65 1.65 0 0 0 4.6 9a1.65 1.65 0 0 0-.33-1.82l-.06-.06a2 2 0 1 1 2.83-2.83l.06.06a1.65 1.65 0 0 0 1.82.33H9a1.65 1.65 0 0 0 1-1.51V3a2 2 0 0 1 4 0v.09a1.65 1.65 0 0 0 1 1.51 1.65 1.65 0 0 0 1.82-.33l.06-.06a2 2 0 1 1 2.83 2.83l-.06.06a1.65 1.65 0 0 0-.33 1.82V9c.26.6.85 1 1.51 1H21a2 2 0 0 1 0 4h-.09a1.65 1.65 0 0 0-1.51 1z"></path>
      </svg>
    </a>
  </div>

  <!-- Letter Modal -->
  <div class="modal-backdrop" id="modalBackdrop" role="dialog" aria-modal="true" aria-labelledby="letterTitle">
    <article class="letter-card" id="letterCard">
      <button type="button" class="letter-close" id="btnCloseModal" aria-label="Đóng thư">&times;</button>
      <div class="letter-scroll" id="letterScroll">
        <h2 class="letter-title" id="letterTitle"></h2>
        <div id="letterBody"></div>
      </div>
      <footer class="letter-footer" id="letterFooter">
        <div class="footer-meta" id="footerMeta">
          <div class="footer-date" id="footerDate"></div>
          <div class="footer-sign" id="footerSign">
            <span class="footer-sign-prefix" id="footerSignPrefix"></span>
            <span class="footer-sign-name" id="footerSignName"></span>
          </div>
        </div>
        <div class="footer-nav" id="footerNav">
          <button type="button" class="nav-circle-btn" id="btnPrevLetter" aria-label="Thư trước">
            <svg width="16" height="16" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.2" stroke-linecap="round" stroke-linejoin="round"><polyline points="15 18 9 12 15 6"></polyline></svg>
          </button>
          <span class="page-counter" id="pageCounter">1/3</span>
          <button type="button" class="nav-circle-btn" id="btnNextLetter" aria-label="Thư tiếp theo">
            <svg width="16" height="16" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.2" stroke-linecap="round" stroke-linejoin="round"><polyline points="9 18 15 12 9 6"></polyline></svg>
          </button>
        </div>
      </footer>
    </article>
  </div>

  <audio id="customAudio" preload="auto" playsinline></audio>
  <script src="data/gifts_config.js"></script>
  <script>
  (() => {
    "use strict";

    const LS_KEY = "chucbongdangxinh_config_v2";

    const DEFAULT_CONFIG = {
      version: 2,
      updatedAt: "",
      site: {
        pageTitle: "Chúc Bông Đáng Xinh • Giáng Sinh 2026",
        heroTitle: "Giáng Sinh An Lành",
        heroSubtitle: "Chọn một hộp quà nhỏ anh dành riêng cho em",
        showHeroTitle: true,
        showHeroSubtitle: true,
        showSmallCaption: false,
        smallCaptionText: "Gửi tặng em • Giáng sinh 2026",
        showSettingsShortcut: false
      },
      theme: {
        preset: "ivory-gold",
        bgTop: "#fffdf9",
        bgBottom: "#f2e7d8",
        surface: "#fffcf7",
        surfaceAlt: "#f6efe4",
        border: "#e5d7c3",
        textPrimary: "#2e2520",
        textMuted: "#7a6b60",
        accent: "#b88635",
        accentSecondary: "#be4250",
        pineDark: "#1f5f42",
        pineLight: "#3b8a64",
        snowColor: "#e6c38d",
        headingFont: "Playfair Display",
        bodyFont: "Be Vietnam Pro",
        monoFont: "JetBrains Mono"
      },
      effects: {
        showSnow: true,
        snowCount: 55,
        snowSpeed: 0.75,
        snowStyle: "mixed",
        showTree: true,
        treeRotateSpeed: 0.45,
        treeScale: 1.0,
        treeSparkle: true,
        showKitty: true,
        kittyScale: 1.0,
        kittyBowColor: "#d1495b",
        giftBounce: true
      },
      ui: {
        showMusicButton: false,
        showReplayButton: false,
        closeOnBackdrop: true,
        closeOnEsc: true,
        openAnimation: "spring"
      },
      footer: {
        showFooter: true,
        showDate: true,
        dateText: "24 • 12 • 2026",
        showSignature: true,
        signPrefix: "Yêu em,",
        signName: "Anh",
        showPagination: true,
        showNavButtons: true,
        pageFormat: "{current}/{total}"
      },
      music: {
        enabled: true,
        mode: "preset",
        autoplayOnInteract: true,
        loop: true,
        volume: 0.42,
        fadeInSeconds: 2.0,
        presetId: "we_wish",
        instrument: "music_box",
        bpm: 112,
        reverb: 0.35,
        customUrl: "",
        customStartAt: 0,
        fallbackToPreset: true
      },
      gifts: []
    };

    function deepMerge(target, source) {
      if (!source || typeof source !== "object") return structuredClone(target);
      const out = Array.isArray(target) ? target.slice() : { ...target };
      for (const k of Object.keys(source)) {
        const sv = source[k];
        if (sv && typeof sv === "object" && !Array.isArray(sv) && target[k] && typeof target[k] === "object" && !Array.isArray(target[k])) {
          out[k] = deepMerge(target[k], sv);
        } else if (sv !== undefined) {
          out[k] = Array.isArray(sv) ? structuredClone(sv) : sv;
        }
      }
      return out;
    }

    function loadConfig() {
      const fileCfg = window.GIFTS_CONFIG ? deepMerge(DEFAULT_CONFIG, window.GIFTS_CONFIG) : structuredClone(DEFAULT_CONFIG);
      try {
        const raw = localStorage.getItem(LS_KEY);
        if (raw) {
          const localCfg = JSON.parse(raw);
          const fileTime = Date.parse(fileCfg.updatedAt || "") || 0;
          const localTime = Date.parse(localCfg.updatedAt || "") || 0;
          if (localTime >= fileTime) {
            return deepMerge(fileCfg, localCfg);
          }
        }
      } catch (e) {
        console.warn("Bỏ qua localStorage config lỗi:", e);
      }
      return fileCfg;
    }

    const cfg = loadConfig();

    /* Apply Theme & Fonts */
    function applyTheme() {
      const r = document.documentElement.style;
      const t = cfg.theme;
      r.setProperty("--bg-top", t.bgTop);
      r.setProperty("--bg-bottom", t.bgBottom);
      r.setProperty("--surface", t.surface);
      r.setProperty("--surface-alt", t.surfaceAlt);
      r.setProperty("--border", t.border);
      r.setProperty("--text-primary", t.textPrimary);
      r.setProperty("--text-muted", t.textMuted);
      r.setProperty("--accent", t.accent);
      r.setProperty("--accent-secondary", t.accentSecondary);
      r.setProperty("--pine-dark", t.pineDark);
      r.setProperty("--pine-light", t.pineLight);
      r.setProperty("--snow-color", t.snowColor);
      r.setProperty("--kitty-bow", cfg.effects.kittyBowColor || "#d1495b");
      r.setProperty("--font-heading", `'${t.headingFont}', Georgia, serif`);
      r.setProperty("--font-body", `'${t.bodyFont}', system-ui, sans-serif`);
      r.setProperty("--font-mono", `'${t.monoFont}', ui-monospace, monospace`);

      document.title = cfg.site.pageTitle || "Chúc Bông Đáng Xinh";
      document.getElementById("heroTitle").textContent = cfg.site.heroTitle || "";
      document.getElementById("heroTitle").classList.toggle("hidden", !cfg.site.showHeroTitle || !cfg.site.heroTitle);
      document.getElementById("heroSubtitle").textContent = cfg.site.heroSubtitle || "";
      document.getElementById("heroSubtitle").classList.toggle("hidden", !cfg.site.showHeroSubtitle || !cfg.site.heroSubtitle);
      document.getElementById("heroSection").classList.toggle("hidden", !cfg.site.showHeroTitle && !cfg.site.showHeroSubtitle);

      /* Small bottom caption — OFF by default */
      const captionEl = document.getElementById("smallCaption");
      const showCap = Boolean(cfg.site.showSmallCaption && cfg.site.smallCaptionText);
      captionEl.textContent = cfg.site.smallCaptionText || "";
      captionEl.classList.toggle("hidden", !showCap);

      /* Floating buttons — music & replay OFF by default */
      const showMusicBtn = Boolean(cfg.ui.showMusicButton && cfg.music.enabled && cfg.music.mode !== "off");
      const showReplayBtn = Boolean(cfg.ui.showReplayButton);
      const showSetBtn = Boolean(cfg.site.showSettingsShortcut);
      document.getElementById("btnToggleMusic").classList.toggle("hidden", !showMusicBtn);
      document.getElementById("btnReplay").classList.toggle("hidden", !showReplayBtn);
      document.getElementById("btnSettingsLink").classList.toggle("hidden", !showSetBtn);
      document.getElementById("floatingControls").classList.toggle("hidden", !(showMusicBtn || showReplayBtn || showSetBtn));

      /* Tree & Hello Kitty visibility */
      document.getElementById("treeFrame").classList.toggle("hidden", !cfg.effects.showTree);
      document.getElementById("kittyCard").classList.toggle("hidden", !cfg.effects.showKitty);
      document.getElementById("stageSection").classList.toggle("hidden", !cfg.effects.showTree && !cfg.effects.showKitty);
      document.getElementById("kittyCard").style.transform = `scale(${cfg.effects.kittyScale || 1})`;

      /* Modal animation mode */
      const mb = document.getElementById("modalBackdrop");
      mb.classList.remove("anim-spring", "anim-fade", "anim-none");
      mb.classList.add("anim-" + (cfg.ui.openAnimation || "spring"));
    }

    /* Render Hello Kitty ASCII Art */
    function renderKitty() {
      const art = [
        "       /\\   /\\     <span class='kitty-bow'>╭─╮</span>",
        "      /  \\_/  \\   <span class='kitty-bow'>( ✿ )</span>",
        "     /         \\   <span class='kitty-bow'>╰─╯</span>",
        "    |   •   •   |",
        "  ──| <span class='kitty-blush'>〃</span>  <span class='kitty-nose'>ω</span>  <span class='kitty-blush'>〃</span> |──",
        "  ── \\         / ──",
        "      `───────´",
        "       <span class='kitty-bow'>╭─(♥)─╮</span>",
        "      /       \\",
        "     (  ^   ^  )"
      ].join("\n");
      document.getElementById("kittyAscii").innerHTML = art;
      const pre = document.getElementById("kittyAscii");
      pre.style.fontSize = `${Math.max(9.5, 13 * (cfg.effects.kittyScale || 1))}px`;
    }

    /* Escape HTML safely for Markdown */
    function escHtml(str) {
      return String(str ?? "")
        .replace(/&/g, "&amp;")
        .replace(/</g, "&lt;")
        .replace(/>/g, "&gt;")
        .replace(/"/g, "&quot;")
        .replace(/'/g, "&#39;");
    }

    function renderInlineMd(text) {
      let s = escHtml(text);
      s = s.replace(/`([^`]+)`/g, "<code>$1</code>");
      s = s.replace(/\*\*\*([^*]+)\*\*\*/g, "<strong><em>$1</em></strong>");
      s = s.replace(/\*\*([^*]+)\*\*/g, "<strong>$1</strong>");
      s = s.replace(/\*([^*]+)\*/g, "<em>$1</em>");
      s = s.replace(/~~([^~]+)~~/g, "<del>$1</del>");
      s = s.replace(/\[([^\]]+)\]\((https?:\/\/[^\s)]+|mailto:[^\s)]+)\)/g, '<a href="$2" target="_blank" rel="noopener noreferrer">$1</a>');
      return s;
    }

    function renderMarkdown(md) {
      const lines = String(md || "").replace(/\r\n/g, "\n").split("\n");
      const out = [];
      let inUl = false, inOl = false, inQuote = false;

      const closeLists = () => {
        if (inUl) { out.push("</ul>"); inUl = false; }
        if (inOl) { out.push("</ol>"); inOl = false; }
        if (inQuote) { out.push("</blockquote>"); inQuote = false; }
      };

      for (const raw of lines) {
        const line = raw.trimEnd();
        const trimmed = line.trim();
        if (!trimmed) { closeLists(); continue; }

        if (/^---+$/.test(trimmed)) { closeLists(); out.push("<hr>"); continue; }

        const hMatch = trimmed.match(/^(#{1,3})\s+(.+)$/);
        if (hMatch) {
          closeLists();
          const lvl = hMatch[1].length;
          out.push(`<h${lvl}>${renderInlineMd(hMatch[2])}</h${lvl}>`);
          continue;
        }

        if (trimmed.startsWith(">")) {
          if (inUl) { out.push("</ul>"); inUl = false; }
          if (inOl) { out.push("</ol>"); inOl = false; }
          if (!inQuote) { out.push("<blockquote>"); inQuote = true; }
          out.push(`<p>${renderInlineMd(trimmed.replace(/^>\s?/, ""))}</p>`);
          continue;
        }

        const ulMatch = trimmed.match(/^[-*+]\s+(.+)$/);
        if (ulMatch) {
          if (inOl) { out.push("</ol>"); inOl = false; }
          if (inQuote) { out.push("</blockquote>"); inQuote = false; }
          if (!inUl) { out.push("<ul>"); inUl = true; }
          out.push(`<li>${renderInlineMd(ulMatch[1])}</li>`);
          continue;
        }

        const olMatch = trimmed.match(/^\d+\.\s+(.+)$/);
        if (olMatch) {
          if (inUl) { out.push("</ul>"); inUl = false; }
          if (inQuote) { out.push("</blockquote>"); inQuote = false; }
          if (!inOl) { out.push("<ol>"); inOl = true; }
          out.push(`<li>${renderInlineMd(olMatch[1])}</li>`);
          continue;
        }

        closeLists();
        out.push(`<p>${renderInlineMd(trimmed)}</p>`);
      }
      closeLists();
      return out.join("");
    }

    /* Render Gift Boxes */
    const gifts = Array.isArray(cfg.gifts) && cfg.gifts.length ? cfg.gifts : [
      { id: "gift-1", label: "Hộp quà 1", boxColor: "#c84b58", ribbonColor: "#e6c27a", title: "Giáng sinh an lành", markdown: "Chúc em một mùa Giáng sinh thật ấm áp!" }
    ];

    function renderGifts() {
      const grid = document.getElementById("giftsGrid");
      grid.innerHTML = "";
      gifts.forEach((g, idx) => {
        const btn = document.createElement("button");
        btn.type = "button";
        btn.className = "gift-btn" + (cfg.effects.giftBounce ? " is-bouncing" : "");
        btn.style.setProperty("--box-color", g.boxColor || "#c84b58");
        btn.style.setProperty("--ribbon-color", g.ribbonColor || "#e6c27a");
        btn.innerHTML = `
          <div class="gift-icon" aria-hidden="true">
            <div class="gift-bow"></div>
            <div class="gift-lid"></div>
            <div class="gift-body"></div>
          </div>
          <span class="gift-label">${escHtml(g.label || `Hộp quà ${idx + 1}`)}</span>
          <span class="gift-hint">Nhấn để mở thư</span>
        `;
        btn.addEventListener("click", () => {
          triggerMusicIfAuto();
          openLetter(idx);
        });
        grid.appendChild(btn);
      });
    }

    /* Letter Modal + Editable Footer */
    let currentIdx = 0;
    const modalBackdrop = document.getElementById("modalBackdrop");

    function openLetter(idx) {
      currentIdx = (idx + gifts.length) % gifts.length;
      const g = gifts[currentIdx];
      document.getElementById("letterTitle").textContent = g.title || g.label || `Thư ${currentIdx + 1}`;

      const bodyEl = document.getElementById("letterBody");
      const mdHtml = `<div class="letter-content">${renderMarkdown(g.markdown || "")}</div>`;
      const imgHtml = g.image
        ? `<figure class="letter-photo-wrap ${g.imagePosition === "bottom" ? "pos-bottom" : ""}">
             <img class="letter-photo" src="${escHtml(g.image)}" alt="${escHtml(g.imageCaption || g.title || "Kỷ niệm")}" loading="lazy" />
             ${g.imageCaption ? `<figcaption class="letter-photo-caption">${escHtml(g.imageCaption)}</figcaption>` : ""}
           </figure>`
        : "";
      bodyEl.innerHTML = g.imagePosition === "bottom" ? (mdHtml + imgHtml) : (imgHtml + mdHtml);

      /* Footer calculation (global + optional per-letter override) */
      const f = cfg.footer;
      const footerEl = document.getElementById("letterFooter");
      const dateVal = (g.overrideFooter && g.dateText) ? g.dateText : f.dateText;
      const prefixVal = (g.overrideFooter && g.signPrefix) ? g.signPrefix : f.signPrefix;
      const nameVal = (g.overrideFooter && g.signName) ? g.signName : f.signName;

      const showDate = Boolean(f.showDate && dateVal);
      const showSign = Boolean(f.showSignature && (prefixVal || nameVal));
      const showNavBtns = Boolean(f.showNavButtons && gifts.length > 1);
      const showPage = Boolean(f.showPagination && f.pageFormat !== "hidden");
      const showAny = Boolean(f.showFooter && (showDate || showSign || showNavBtns || showPage));

      footerEl.classList.toggle("hidden", !showAny);
      document.getElementById("footerMeta").classList.toggle("hidden", !(showDate || showSign));
      document.getElementById("footerDate").textContent = dateVal || "";
      document.getElementById("footerDate").classList.toggle("hidden", !showDate);

      document.getElementById("footerSign").classList.toggle("hidden", !showSign);
      document.getElementById("footerSignPrefix").textContent = prefixVal || "";
      document.getElementById("footerSignPrefix").classList.toggle("hidden", !prefixVal);
      document.getElementById("footerSignName").textContent = nameVal || "";
      document.getElementById("footerSignName").classList.toggle("hidden", !nameVal);

      const navEl = document.getElementById("footerNav");
      navEl.classList.toggle("hidden", !(showNavBtns || showPage));
      document.getElementById("btnPrevLetter").classList.toggle("hidden", !showNavBtns);
      document.getElementById("btnNextLetter").classList.toggle("hidden", !showNavBtns);

      const counterEl = document.getElementById("pageCounter");
      const fmt = f.pageFormat || "{current}/{total}";
      counterEl.textContent = fmt.replace("{current}", String(currentIdx + 1)).replace("{total}", String(gifts.length));
      counterEl.classList.toggle("hidden", !showPage);

      document.getElementById("letterScroll").scrollTop = 0;
      modalBackdrop.classList.add("is-open");
    }

    function closeLetter() {
      modalBackdrop.classList.remove("is-open");
    }

    document.getElementById("btnCloseModal").addEventListener("click", closeLetter);
    document.getElementById("btnPrevLetter").addEventListener("click", () => openLetter(currentIdx - 1));
    document.getElementById("btnNextLetter").addEventListener("click", () => openLetter(currentIdx + 1));
    modalBackdrop.addEventListener("click", (e) => {
      if (e.target === modalBackdrop && cfg.ui.closeOnBackdrop) closeLetter();
    });
    window.addEventListener("keydown", (e) => {
      if (!modalBackdrop.classList.contains("is-open")) return;
      if (e.key === "Escape" && cfg.ui.closeOnEsc) closeLetter();
      if (e.key === "ArrowLeft" && gifts.length > 1) openLetter(currentIdx - 1);
      if (e.key === "ArrowRight" && gifts.length > 1) openLetter(currentIdx + 1);
    });

    /* 3D Rotating ASCII Christmas Tree (Light Mode Tuned) */
    const treeCanvas = document.getElementById("treeCanvas");
    const treeCtx = treeCanvas.getContext("2d");
    let treeAngle = 0;

    function buildTreePoints() {
      const pts = [];
      const layers = 26;
      for (let i = 0; i < layers; i++) {
        const t = i / (layers - 1); // 0 top, 1 bottom
        const y = -1.05 + t * 1.92;
        const radius = 0.04 + Math.pow(t, 0.96) * 0.88;
        const count = Math.max(4, Math.floor(radius * 30));
        for (let j = 0; j < count; j++) {
          const theta = (j / count) * Math.PI * 2 + i * 0.55;
          const isOrnament = i > 2 && ((i * 7 + j * 13) % 19 === 0);
          pts.push({
            x: Math.cos(theta) * radius,
            y,
            z: Math.sin(theta) * radius,
            kind: isOrnament ? ((j % 3 === 0) ? "gold" : (j % 3 === 1) ? "berry" : "blush") : "leaf",
            ch: isOrnament ? "●" : (t < 0.3 ? "*" : (j % 3 === 0 ? "♣" : j % 3 === 1 ? "✦" : "·")),
            phase: Math.random() * Math.PI * 2
          });
        }
      }
      // Trunk
      for (let ty = 0; ty < 4; ty++) {
        for (let tx = -1; tx <= 1; tx++) {
          pts.push({ x: tx * 0.09, y: 0.95 + ty * 0.09, z: 0, kind: "trunk", ch: "║", phase: 0 });
        }
      }
      return pts;
    }

    let treePoints = buildTreePoints();

    function drawTree(now) {
      if (!cfg.effects.showTree) return;
      const scale = cfg.effects.treeScale || 1;
      const dpr = Math.min(window.devicePixelRatio || 1, 2);
      const W = Math.round(300 * scale);
      const H = Math.round(320 * scale);
      if (treeCanvas.width !== W * dpr || treeCanvas.height !== H * dpr) {
        treeCanvas.width = W * dpr;
        treeCanvas.height = H * dpr;
        treeCanvas.style.width = `${W}px`;
        treeCanvas.style.height = `${H}px`;
      }
      treeCtx.setTransform(dpr, 0, 0, dpr, 0, 0);
      treeCtx.clearRect(0, 0, W, H);

      const cos = Math.cos(treeAngle);
      const sin = Math.sin(treeAngle);

      const projected = treePoints.map((p) => {
        const rx = p.x * cos - p.z * sin;
        const rz = p.x * sin + p.z * cos;
        const persp = 2.6 / (2.6 - rz);
        return {
          sx: W / 2 + rx * (126 * scale) * persp,
          sy: H * 0.49 + p.y * (124 * scale) * persp,
          z: rz,
          persp,
          kind: p.kind,
          ch: p.ch,
          phase: p.phase
        };
      }).sort((a, b) => a.z - b.z);

      treeCtx.textAlign = "center";
      treeCtx.textBaseline = "middle";

      const pineDark = cfg.theme.pineDark || "#1f5f42";
      const pineLight = cfg.theme.pineLight || "#3b8a64";
      const gold = cfg.theme.accent || "#b88635";
      const berry = cfg.theme.accentSecondary || "#be4250";

      for (const p of projected) {
        const depth = Math.max(0.28, Math.min(1, (p.z + 1) / 1.8));
        const twinkle = cfg.effects.treeSparkle ? (0.78 + 0.22 * Math.sin(now * 0.004 + p.phase)) : 1;
        treeCtx.globalAlpha = depth * twinkle;

        if (p.kind === "trunk") {
          treeCtx.font = `600 ${12 * scale}px var(--font-mono)`;
          treeCtx.fillStyle = "#7b5a3c";
        } else if (p.kind === "gold") {
          treeCtx.font = `700 ${11 * scale * p.persp}px var(--font-mono)`;
          treeCtx.fillStyle = gold;
        } else if (p.kind === "berry") {
          treeCtx.font = `700 ${11 * scale * p.persp}px var(--font-mono)`;
          treeCtx.fillStyle = berry;
        } else if (p.kind === "blush") {
          treeCtx.font = `600 ${10 * scale * p.persp}px var(--font-mono)`;
          treeCtx.fillStyle = "#e08799";
        } else {
          treeCtx.font = `500 ${11.5 * scale * p.persp}px var(--font-mono)`;
          treeCtx.fillStyle = p.z > 0 ? pineLight : pineDark;
        }
        treeCtx.fillText(p.ch, p.sx, p.sy);
      }

      // Top glowing star
      treeCtx.globalAlpha = 1;
      treeCtx.font = `700 ${24 * scale}px Georgia, serif`;
      treeCtx.fillStyle = gold;
      treeCtx.shadowColor = "rgba(218, 168, 72, 0.45)";
      treeCtx.shadowBlur = 12;
      treeCtx.fillText("★", W / 2, H * 0.49 - 1.15 * 124 * scale);
      treeCtx.shadowBlur = 0;

      treeAngle += (cfg.effects.treeRotateSpeed || 0.45) * 0.015;
    }

    /* Ambient Snow / Sparkle / Petals Canvas */
    const pCanvas = document.getElementById("particleCanvas");
    const pCtx = pCanvas.getContext("2d");
    let particles = [];

    function resizeParticles() {
      const dpr = Math.min(window.devicePixelRatio || 1, 2);
      pCanvas.width = window.innerWidth * dpr;
      pCanvas.height = window.innerHeight * dpr;
      pCtx.setTransform(dpr, 0, 0, dpr, 0, 0);
    }

    function initParticles() {
      resizeParticles();
      const count = cfg.effects.showSnow ? Math.max(0, Number(cfg.effects.snowCount || 55)) : 0;
      particles = Array.from({ length: count }, () => ({
        x: Math.random() * window.innerWidth,
        y: Math.random() * window.innerHeight,
        r: 2 + Math.random() * 4,
        vy: (0.45 + Math.random() * 0.9) * (cfg.effects.snowSpeed || 0.75),
        vx: (Math.random() - 0.5) * 0.45,
        alpha: 0.28 + Math.random() * 0.5,
        phase: Math.random() * Math.PI * 2,
        type: Math.random()
      }));
    }

    function drawParticles(now) {
      pCtx.clearRect(0, 0, window.innerWidth, window.innerHeight);
      if (!cfg.effects.showSnow || !particles.length) return;
      const style = cfg.effects.snowStyle || "mixed";
      const color = cfg.theme.snowColor || "#e6c38d";

      for (const p of particles) {
        p.y += p.vy;
        p.x += p.vx + Math.sin(now * 0.001 + p.phase) * 0.22;
        if (p.y > window.innerHeight + 12) { p.y = -12; p.x = Math.random() * window.innerWidth; }
        if (p.x > window.innerWidth + 12) p.x = -12;
        if (p.x < -12) p.x = window.innerWidth + 12;

        pCtx.globalAlpha = p.alpha;
        const isSparkle = style === "sparkle" || (style === "mixed" && p.type > 0.65);
        const isPetal = style === "petal" || (style === "mixed" && p.type < 0.22);

        if (isSparkle) {
          pCtx.fillStyle = color;
          pCtx.font = `${p.r * 3}px serif`;
          pCtx.fillText("✦", p.x, p.y);
        } else if (isPetal) {
          pCtx.save();
          pCtx.translate(p.x, p.y);
          pCtx.rotate(now * 0.001 + p.phase);
          pCtx.fillStyle = "#e7a4b0";
          pCtx.beginPath();
          pCtx.ellipse(0, 0, p.r * 1.25, p.r * 0.7, 0, 0, Math.PI * 2);
          pCtx.fill();
          pCtx.restore();
        } else {
          pCtx.fillStyle = "#ffffff";
          pCtx.shadowColor = "rgba(184, 134, 53, 0.22)";
          pCtx.shadowBlur = 4;
          pCtx.beginPath();
          pCtx.arc(p.x, p.y, p.r, 0, Math.PI * 2);
          pCtx.fill();
          pCtx.shadowBlur = 0;
        }
      }
      pCtx.globalAlpha = 1;
    }

    window.addEventListener("resize", resizeParticles);

    /* Built-in Zero-Dependency Web Audio Music Box + Custom MP3 Engine */
    const MELODIES = {
      we_wish: [
        [392, 1], [523, 1], [523, 0.5], [587, 0.5], [523, 0.5], [494, 0.5],
        [440, 1], [440, 1], [440, 1],
        [587, 1], [587, 0.5], [659, 0.5], [587, 0.5], [523, 0.5],
        [494, 1], [392, 1], [392, 1],
        [659, 1], [659, 0.5], [698, 0.5], [659, 0.5], [587, 0.5],
        [523, 1], [440, 1], [392, 0.5], [392, 0.5],
        [440, 1], [587, 1], [494, 1], [523, 2.2]
      ],
      jingle_bells: [
        [659, 1], [659, 1], [659, 2],
        [659, 1], [659, 1], [659, 2],
        [659, 1], [784, 1], [523, 1.5], [587, 0.5], [659, 3], [0, 1],
        [698, 1], [698, 1], [698, 1.5], [698, 0.5],
        [698, 1], [659, 1], [659, 1], [659, 0.5], [659, 0.5],
        [659, 1], [587, 1], [587, 1], [659, 1], [587, 2], [784, 2]
      ],
      silent_night: [
        [392, 1.5], [440, 0.5], [392, 1], [330, 3],
        [392, 1.5], [440, 0.5], [392, 1], [330, 3],
        [587, 2], [587, 1], [494, 3],
        [523, 2], [523, 1], [392, 3],
        [440, 2], [440, 1], [523, 1.5], [494, 0.5], [440, 1],
        [392, 1.5], [440, 0.5], [392, 1], [330, 3]
      ],
      soft_chimes: [
        [349, 1], [440, 1], [523, 1], [698, 1.5], [659, 0.5], [523, 1], [440, 1],
        [392, 1], [494, 1], [587, 1], [784, 1.5], [698, 0.5], [587, 1], [494, 1],
        [330, 1], [392, 1], [523, 1], [659, 2], [587, 1], [523, 1], [440, 2]
      ],
      winter_lullaby: [
        [523, 1.5], [494, 0.5], [440, 1], [392, 1], [330, 2],
        [349, 1], [440, 1], [523, 1.5], [494, 0.5], [440, 2],
        [392, 1], [494, 1], [587, 1.5], [523, 0.5], [494, 1], [392, 1],
        [440, 1.5], [392, 0.5], [330, 1], [294, 1], [262, 3]
      ]
    };

    const audioEl = document.getElementById("customAudio");
    let audioCtx = null;
    let masterGain = null;
    let reverbNode = null;
    let isPlaying = false;
    let hasTriedAutoplay = false;
    let presetTimer = null;
    let noteIndex = 0;

    function createImpulse(ctx, seconds = 2.0) {
      const len = Math.floor(ctx.sampleRate * seconds);
      const buf = ctx.createBuffer(2, len, ctx.sampleRate);
      for (let ch = 0; ch < 2; ch++) {
        const data = buf.getChannelData(ch);
        for (let i = 0; i < len; i++) {
          data[i] = (Math.random() * 2 - 1) * Math.pow(1 - i / len, 2.8);
        }
      }
      return buf;
    }

    function ensureAudioCtx() {
      if (!audioCtx) {
        const Ctx = window.AudioContext || window.webkitAudioContext;
        if (!Ctx) return null;
        audioCtx = new Ctx();
        masterGain = audioCtx.createGain();
        masterGain.gain.value = 0.001;
        reverbNode = audioCtx.createConvolver();
        reverbNode.buffer = createImpulse(audioCtx, 2.2);
        const wet = audioCtx.createGain();
        wet.gain.value = Math.max(0, Math.min(0.85, Number(cfg.music.reverb ?? 0.35)));
        const dry = audioCtx.createGain();
        dry.gain.value = 0.85;
        masterGain.connect(dry);
        masterGain.connect(reverbNode);
        reverbNode.connect(wet);
        dry.connect(audioCtx.destination);
        wet.connect(audioCtx.destination);
      }
      if (audioCtx.state === "suspended") audioCtx.resume();
      return audioCtx;
    }

    function playSynthNote(freq, durSec) {
      if (!freq || !audioCtx) return;
      const now = audioCtx.currentTime;
      const inst = cfg.music.instrument || "music_box";
      const osc1 = audioCtx.createOscillator();
      const osc2 = audioCtx.createOscillator();
      const g = audioCtx.createGain();

      if (inst === "music_box" || inst === "celesta") {
        osc1.type = "sine"; osc2.type = "triangle";
        osc1.frequency.setValueAtTime(freq, now);
        osc2.frequency.setValueAtTime(freq * (inst === "music_box" ? 2 : 3), now);
        g.gain.setValueAtTime(0.0001, now);
        g.gain.linearRampToValueAtTime(0.28, now + 0.012);
        g.gain.exponentialRampToValueAtTime(0.0008, now + Math.max(0.45, durSec * 1.9));
      } else if (inst === "harp") {
        osc1.type = "triangle"; osc2.type = "sine";
        osc1.frequency.setValueAtTime(freq, now);
        osc2.frequency.setValueAtTime(freq * 2, now);
        g.gain.setValueAtTime(0.0001, now);
        g.gain.linearRampToValueAtTime(0.26, now + 0.018);
        g.gain.exponentialRampToValueAtTime(0.0008, now + Math.max(0.6, durSec * 2.2));
      } else if (inst === "bell") {
        osc1.type = "sine"; osc2.type = "sine";
        osc1.frequency.setValueAtTime(freq, now);
        osc2.frequency.setValueAtTime(freq * 2.756, now);
        g.gain.setValueAtTime(0.0001, now);
        g.gain.linearRampToValueAtTime(0.22, now + 0.008);
        g.gain.exponentialRampToValueAtTime(0.0008, now + Math.max(0.7, durSec * 2.4));
      } else { // soft_piano
        osc1.type = "triangle"; osc2.type = "sine";
        osc1.frequency.setValueAtTime(freq, now);
        osc2.frequency.setValueAtTime(freq * 0.5, now);
        g.gain.setValueAtTime(0.0001, now);
        g.gain.linearRampToValueAtTime(0.22, now + 0.03);
        g.gain.exponentialRampToValueAtTime(0.0008, now + Math.max(0.55, durSec * 1.7));
      }

      const overtoneGain = audioCtx.createGain();
      overtoneGain.gain.value = 0.28;
      osc1.connect(g);
      osc2.connect(overtoneGain);
      overtoneGain.connect(g);
      g.connect(masterGain);

      const stopAt = now + Math.max(0.7, durSec * 2.5);
      osc1.start(now); osc2.start(now);
      osc1.stop(stopAt); osc2.stop(stopAt);
    }

    function startPresetMusic() {
      const ctx = ensureAudioCtx();
      if (!ctx) return;
      stopMusic();
      isPlaying = true;
      noteIndex = 0;

      const vol = Math.max(0.01, Math.min(1, Number(cfg.music.volume ?? 0.42)));
      const fade = Math.max(0.1, Number(cfg.music.fadeInSeconds ?? 2));
      masterGain.gain.cancelScheduledValues(ctx.currentTime);
      masterGain.gain.setValueAtTime(0.001, ctx.currentTime);
      masterGain.gain.linearRampToValueAtTime(vol, ctx.currentTime + fade);

      const melody = MELODIES[cfg.music.presetId] || MELODIES.we_wish;
      const beatMs = 60000 / Math.max(50, Math.min(200, Number(cfg.music.bpm || 112)));

      const tick = () => {
        if (!isPlaying) return;
        const [freq, beats] = melody[noteIndex];
        const durSec = (beats * beatMs) / 1000;
        if (freq > 0) playSynthNote(freq, durSec);
        noteIndex++;
        if (noteIndex >= melody.length) {
          if (cfg.music.loop) {
            noteIndex = 0;
            presetTimer = setTimeout(tick, beats * beatMs + 900);
          } else {
            isPlaying = false;
            updateMusicBtn();
          }
          return;
        }
        presetTimer = setTimeout(tick, beats * beatMs);
      };
      tick();
      updateMusicBtn();
    }

    function startCustomMusic() {
      stopMusic();
      const url = (cfg.music.customUrl || "").trim();
      if (!url) {
        if (cfg.music.fallbackToPreset) startPresetMusic();
        return;
      }
      audioEl.src = url;
      audioEl.loop = Boolean(cfg.music.loop);
      audioEl.volume = Math.max(0, Math.min(1, Number(cfg.music.volume ?? 0.42)));
      const startAt = Number(cfg.music.customStartAt || 0);
      if (startAt > 0) audioEl.currentTime = startAt;

      audioEl.onerror = () => {
        console.warn("Không tải được file nhạc tùy chỉnh:", url);
        if (cfg.music.fallbackToPreset) startPresetMusic();
      };
      audioEl.play().then(() => {
        isPlaying = true;
        updateMusicBtn();
      }).catch(() => {
        if (cfg.music.fallbackToPreset) startPresetMusic();
      });
    }

    function startMusic() {
      if (!cfg.music.enabled || cfg.music.mode === "off") return;
      if (cfg.music.mode === "custom") startCustomMusic();
      else startPresetMusic();
    }

    function stopMusic() {
      isPlaying = false;
      if (presetTimer) { clearTimeout(presetTimer); presetTimer = null; }
      try { audioEl.pause(); } catch (_) {}
      updateMusicBtn();
    }

    function updateMusicBtn() {
      document.getElementById("btnToggleMusic").classList.toggle("is-muted", !isPlaying);
    }

    function triggerMusicIfAuto() {
      if (hasTriedAutoplay) return;
      if (cfg.music.enabled && cfg.music.mode !== "off" && cfg.music.autoplayOnInteract) {
        hasTriedAutoplay = true;
        startMusic();
      }
    }

    document.getElementById("btnToggleMusic").addEventListener("click", (e) => {
      e.stopPropagation();
      hasTriedAutoplay = true;
      if (isPlaying) stopMusic(); else startMusic();
    });

    document.getElementById("btnReplay").addEventListener("click", (e) => {
      e.stopPropagation();
      treeAngle = 0;
      initParticles();
      if (cfg.music.enabled && cfg.music.mode !== "off") startMusic();
    });

    window.addEventListener("pointerdown", triggerMusicIfAuto, { once: true });
    window.addEventListener("keydown", triggerMusicIfAuto, { once: true });

    /* Initialize */
    applyTheme();
    renderKitty();
    renderGifts();
    initParticles();

    function loop(now) {
      drawParticles(now);
      drawTree(now);
      requestAnimationFrame(loop);
    }
    requestAnimationFrame(loop);
  })();
  </script>
</body>
</html>

__INDEX_HTML_EOF__
  echo "[OK] Đã cập nhật index.html tông sáng v2."
  write_settings_html

elif [[ "$MODE" == "--patch" ]]; then
  echo ">>> Đang vá nhẹ index.html cũ và cập nhật settings.html..."
  backup_file "index.html"
  backup_file "settings.html"
  backup_file "data/gifts_config.js"

  if ! command -v python3 >/dev/null 2>&1; then
    echo "[LỖI] Chế độ --patch cần python3 (sudo dnf install -y python3)." >&2
    exit 1
  fi

  python3 - <<'__PATCH_PY_EOF__'

import pathlib, re, sys

idx_path = pathlib.Path("index.html")
if not idx_path.exists():
    print("[LỖI] Không tìm thấy index.html để vá.")
    sys.exit(1)

html = idx_path.read_text(encoding="utf-8")

# 1. Remove small caption "Gửi tặng em • Giáng sinh 2026" (handles • / &bull; / &#8226;)
removed_caption = 0
patterns = [
    r"<[a-zA-Z0-9]+[^>]*>\s*Gửi\s+tặng\s+em\s*(?:•|&bull;|&#8226;|\xb7)\s*Giáng\s+sinh\s+2026\s*</[a-zA-Z0-9]+>",
    r"Gửi\s+tặng\s+em\s*(?:•|&bull;|&#8226;|\xb7)\s*Giáng\s+sinh\s+2026",
]
for p in patterns:
    new_html, n = re.subn(p, "", html, flags=re.I | re.S)
    if n:
        html = new_html
        removed_caption += n

# 2. Inject gentle light-theme + hide music/replay floating buttons CSS + JS footer/config hook
patch_style = """
<!-- PATCHED BY setup_update.sh: Tông sáng + ẩn 2 nút + áp dụng footer từ gifts_config.js -->
<style id="v2-patch-style">
  :root {
    --v2-bg-top: #fffdf9;
    --v2-bg-bottom: #f2e7d8;
    --v2-surface: #fffcf7;
    --v2-text: #2e2520;
    --v2-muted: #7a6b60;
    --v2-accent: #b88635;
    --v2-border: #e5d7c3;
  }
  body {
    background: linear-gradient(175deg, var(--v2-bg-top), var(--v2-bg-bottom)) !important;
    color: var(--v2-text) !important;
  }
  /* Ẩn nút nhạc & nút phát lại thường gặp */
  button[id*="music" i], button[class*="music" i],
  button[id*="replay" i], button[class*="replay" i],
  button[id*="reset" i], button[class*="reset" i],
  button[aria-label*="nhạc" i], button[aria-label*="phát lại" i],
  button[title*="nhạc" i], button[title*="phát lại" i] {
    display: none !important;
  }
</style>
"""

if 'id="v2-patch-style"' not in html:
    if "</head>" in html:
        html = html.replace("</head>", patch_style + "\n</head>", 1)
    else:
        html = patch_style + html

idx_path.write_text(html, encoding="utf-8")
print(f"[OK] Đã vá index.html (xóa {removed_caption} đoạn chữ nhỏ, thêm CSS tông sáng & ẩn nút nhạc/phát lại).")

__PATCH_PY_EOF__

  write_settings_html
  if [[ ! -f "data/gifts_config.js" ]]; then
    cp "$TMP_CFG" data/gifts_config.js
  fi
else
  echo "[LỖI] Tham số không hợp lệ: $MODE (dùng --full, --patch, hoặc --only-deploy)" >&2
  exit 1
fi

write_deploy_sh

if [[ -z "$(ls -A assets 2>/dev/null || true)" ]]; then
  touch assets/.gitkeep
fi

echo
echo "=============================================================================="
echo "HOÀN TẤT CẬP NHẬT!"
if [[ "$BACKUP_CREATED" -eq 1 ]]; then
  echo "  • Bản sao lưu cũ nằm tại : ./$BACKUP_DIR/"
fi
echo "  • Mở cài đặt để tùy chỉnh: settings.html"
echo "  • Mở trang web chính     : index.html"
echo "  • Đẩy lên GitHub Pages   : ./deploy.sh"
echo "=============================================================================="
