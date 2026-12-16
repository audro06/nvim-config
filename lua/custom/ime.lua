-- 한/영 입력기 자동 전환 (settings.lua에서 require)
--  insert 모드(터미널 모드 포함)를 나가면 입력기를 영어로 바꾸고, 다시 들어가면 원래대로(한글이었으면 한글로) 돌린다.
--  normal 모드에서 한글 상태로 hjkl 등을 눌러 명령이 안 먹는 문제를 막는다.
--  - 명령줄(:, /)에서 한글을 쓰고 나오거나, 다른 창에 갔다가 돌아오거나, nvim을 켤 때도 normal 모드면 영어로 바꾼다
--  - WSL: Windows 입력기의 한/영 상태를 PowerShell로 바꾼다 (화면을 켤 때 PowerShell 하나를 띄워 두고 명령만 보냄)
--  - macOS: macism으로 입력 소스를 바꾼다 (scripts/bootstrap.sh가 설치). 영어 쪽은 마지막으로 쓴 com.apple.keylayout.* 입력 소스
--  - 그 밖의 환경(ssh 접속, 리눅스 데스크톱 등)이나 화면 없는 nvim에서는 아무것도 하지 않는다
--  - 끄기: vim.g.ime_auto_switch = false (settings.lua에서 이 파일을 불러오기 전에)

local M = {}

-- 백엔드: leave(insert를 나감: 지금 상태를 기억하고 영어로), off(기억은 그대로 두고 영어로), enter(기억한 상태로 되돌림)
local backend

-- ---------------------------------------------------------------- WSL (Windows 입력기)
-- 터미널 창(맨 앞 창)의 입력기에 WM_IME_CONTROL을 보낸다. 변환 모드의 1번 비트(IME_CMODE_NATIVE)가 한글 상태
local windows_helper = table.concat {
  'using System;using System.Runtime.InteropServices;',
  'public static class NvimIme{',
  '[DllImport("user32.dll")]static extern IntPtr GetForegroundWindow();',
  '[DllImport("imm32.dll")]static extern IntPtr ImmGetDefaultIMEWnd(IntPtr h);',
  '[DllImport("user32.dll")]static extern IntPtr SendMessage(IntPtr h,uint m,IntPtr w,IntPtr l);',
  'static bool saved;',
  'static IntPtr Wnd(){return ImmGetDefaultIMEWnd(GetForegroundWindow());}',
  'static void Set(IntPtr w,int m){SendMessage(w,0x283,(IntPtr)2,(IntPtr)m);}', -- IMC_SETCONVERSIONMODE
  -- 입력기 창이 없거나 이상한 값(0xFFFF 등)을 돌려주는 창은 건드리지 않는다 (-1)
  'static int Get(IntPtr w){if(w==IntPtr.Zero)return -1;',
  'int m=(int)SendMessage(w,0x283,(IntPtr)1,IntPtr.Zero);return (m<0||m>=0xFFFF)?-1:m;}', -- IMC_GETCONVERSIONMODE
  'public static int Mode(){return Get(Wnd());}',
  'public static void Off(){IntPtr w=Wnd();int m=Get(w);if(m>0&&(m&1)!=0)Set(w,m&~1);}',
  'public static void Leave(){IntPtr w=Wnd();int m=Get(w);saved=m>0&&(m&1)!=0;if(saved)Set(w,m&~1);}',
  'public static void Enter(){if(!saved)return;IntPtr w=Wnd();int m=Get(w);if(m>=0)Set(w,m|1);}',
  '}',
}

local function windows_backend()
  local job
  local function record(_, data)
    for _, line in ipairs(data) do
      line = line:gsub('\r$', '')
      if line ~= '' then table.insert(M.log, line) end
    end
  end
  local function start()
    job = vim.fn.jobstart({ 'powershell.exe', '-NoProfile', '-NonInteractive', '-Command', '-' }, {
      on_stdout = record,
      on_stderr = record,
      on_exit = function() job = nil end,
    })
    if job <= 0 then
      job = nil
      return
    end
    vim.fn.chansend(job, "Add-Type -TypeDefinition '" .. windows_helper .. "'\n")
  end
  local function send(line)
    if not job then start() end
    if job then vim.fn.chansend(job, line .. '\n') end
  end
  return {
    start = start,
    leave = function() send '[NvimIme]::Leave()' end,
    off = function() send '[NvimIme]::Off()' end,
    enter = function() send '[NvimIme]::Enter()' end,
    -- 점검용: 지금 변환 모드를 M.log에 남긴다
    probe = function() send '"mode=" + [NvimIme]::Mode()' end,
  }
end

-- ---------------------------------------------------------------- macOS (입력 소스)
local function macos_backend(cmd)
  local english = 'com.apple.keylayout.ABC'
  local saved
  local function current()
    local id = vim.trim(vim.system({ cmd }, { text = true }):wait().stdout or '')
    if id:find '^com%.apple%.keylayout%.' then english = id end
    return id
  end
  local function select(id) vim.system { cmd, id } end
  return {
    start = function() end,
    leave = function()
      local id = current()
      saved = (id ~= '' and id ~= english) and id or nil
      if saved then select(english) end
    end,
    off = function()
      local id = current()
      if id ~= '' and id ~= english then select(english) end
    end,
    enter = function()
      if saved then select(saved) end
    end,
  }
end

-- ----------------------------------------------------------------
M.log = {}

function M.setup()
  if vim.g.ime_auto_switch == false then return end
  if vim.fn.has 'wsl' == 1 and vim.fn.executable 'powershell.exe' == 1 then
    backend = windows_backend()
  elseif vim.fn.has 'mac' == 1 then
    local cmd = vim.fn.executable 'macism' == 1 and 'macism' or (vim.fn.executable 'im-select' == 1 and 'im-select')
    if cmd then backend = macos_backend(cmd) end
  end
  if not backend then return end
  M.backend = backend

  local function normal_like() return not vim.fn.mode():find '^[iRt]' end
  local group = vim.api.nvim_create_augroup('custom-ime', { clear = true })
  -- 화면이 붙을 때 시작 (check.sh 같은 화면 없는 nvim에서는 PowerShell을 띄우지 않는다)
  vim.api.nvim_create_autocmd('UIEnter', {
    group = group,
    callback = function()
      backend.start()
      if normal_like() then backend.off() end
    end,
  })
  vim.api.nvim_create_autocmd({ 'InsertLeave', 'TermLeave' }, { group = group, callback = function() backend.leave() end })
  vim.api.nvim_create_autocmd({ 'InsertEnter', 'TermEnter' }, { group = group, callback = function() backend.enter() end })
  vim.api.nvim_create_autocmd({ 'CmdlineLeave', 'FocusGained' }, {
    group = group,
    -- CmdlineLeave 시점에는 아직 명령줄 모드라서, 돌아간 뒤의 모드를 보고 판단
    callback = vim.schedule_wrap(function()
      if normal_like() then backend.off() end
    end),
  })
end

M.setup()

return M
