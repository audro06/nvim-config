-- 함수·변수 정보 보기와 정의로 이동 (VS Code 방식 단축키, settings.lua에서 require)
--  - K / gh: 커서 위치의 정보(시그니처, 인자, 리턴 타입, 문서)를 테두리 있는 팝업으로. 한 번 더 누르면 팝업 안으로 들어가 스크롤
--    팝업은 Esc로 닫는다 (커서를 움직여도 닫힘). gl의 진단 팝업도 같다
--  - Ctrl+클릭 / F12: 정의로 이동
--  - Ctrl+오른쪽 클릭 / 마우스 뒤로 버튼: 정의로 이동하기 전 자리로 돌아가기, 마우스 앞으로 버튼: 다시 가기
--    Ctrl+o(점프 목록)는 정의 이동과 상관없이 예전에 열었던 파일까지 거슬러 올라가므로,
--    태그 스택(정의로 이동할 때만 쌓임, Ctrl+t와 같음)을 쓴다. 더 돌아갈 곳이 없으면 멈추고 알려 준다
--  - Ctrl만 눌렀을 때 반응하는 것은 터미널이 Ctrl 단독 입력을 알려 주지 않아서 만들 수 없다
--  - 키를 누를 때만 동작한다 (마우스를 올려 두면 뜨는 방식은 성능 때문에 쓰지 않음)

local M = {}

function M.hover()
  vim.lsp.buf.hover {
    border = 'rounded',
    max_width = math.min(100, math.floor(vim.o.columns * 0.8)),
    max_height = math.floor(vim.o.lines * 0.5),
  }
end

-- vim.lsp.buf.definition은 이동하기 전 자리를 태그 스택에 쌓는다 (후보가 여럿이면 quickfix 목록)
function M.definition() vim.lsp.buf.definition() end

function M.back()
  if vim.fn.gettagstack().curidx <= 1 then
    vim.notify('돌아갈 위치가 없습니다 (정의로 이동한 기록 없음)', vim.log.levels.INFO)
    return
  end
  vim.cmd 'pop'
end

function M.forward()
  local stack = vim.fn.gettagstack()
  if stack.curidx > stack.length then
    vim.notify('다시 갈 위치가 없습니다', vim.log.levels.INFO)
    return
  end
  vim.cmd 'tag'
end

-- 정보·진단 팝업(open_floating_preview로 연 창) 닫기. 닫은 게 있으면 true
local function close_previews()
  local closed = false
  for _, win in ipairs(vim.api.nvim_tabpage_list_wins(0)) do
    if vim.w[win].lsp_floating_bufnr and vim.api.nvim_win_is_valid(win) then
      vim.api.nvim_win_close(win, true)
      closed = true
    end
  end
  return closed
end

vim.api.nvim_create_autocmd('LspAttach', {
  group = vim.api.nvim_create_augroup('custom-lsp-ui', { clear = true }),
  callback = function(event)
    local function map(lhs, rhs, desc) vim.keymap.set('n', lhs, rhs, { buffer = event.buf, desc = 'LSP: ' .. desc }) end

    -- 서버 기능(supports_method)으로 거르지 않는다: jdtls는 붙은 뒤에 기능을 등록해서 LspAttach 시점에는 hover도 없다고 나온다
    --  (kickstart의 grd도 같은 방식. 정보가 없으면 'No information available'만 뜬다)
    map('K', M.hover, 'Hover documentation')
    map('gh', M.hover, '[H]over documentation')
    map('<F12>', M.definition, 'Goto definition')
    -- 보통 클릭(<LeftMouse>)으로 커서를 그 자리로 옮긴 뒤 이동
    map('<C-LeftMouse>', '<LeftMouse><Cmd>lua require("custom.lsp_ui").definition()<CR>', 'Goto definition (Ctrl+click)')
  end,
})

-- 돌아가기는 LSP가 없는 버퍼에서도 쓰도록 전역
vim.keymap.set('n', '<C-RightMouse>', M.back, { desc = 'Jump back from definition (Ctrl+right click)' })
vim.keymap.set('n', '<X1Mouse>', M.back, { desc = 'Jump back from definition (mouse back button)' })
vim.keymap.set('n', '<X2Mouse>', M.forward, { desc = 'Jump to definition again (mouse forward button)' })

-- Esc: 팝업이 있으면 닫고, 없으면 kickstart대로 검색 강조 끄기 (init.lua의 <Esc> 매핑을 덮어씀)
vim.keymap.set('n', '<Esc>', function()
  if not close_previews() then vim.cmd 'nohlsearch' end
end, { desc = 'Close hover popup / clear search highlight' })

return M
