-- blink.cmp 개인 설정 (init.lua의 blink spec에 opts가 합쳐진다)
--  - Tab(super-tab)이 스니펫 다음 칸으로 점프하는 조건을 좁힌다.
--    blink의 luasnip preset은 커서가 어디 있든 끝내지 않은 스니펫이 있으면 점프해서,
--    다른 곳에서 Tab을 누를 때 들여쓰기 대신 몇십 줄 위/아래로 커서가 날아갔다.
--    커서가 지금 채우는 스니펫 안에 있을 때만 점프하게 한다 (ls.locally_jumpable).
--  - 자주/최근에 고른 항목을 위로 올린다 (frecency). Lua 매처는 이 기능이 없어서
--    Rust 매처를 쓴다. blink가 처음 시작할 때 미리 빌드된 파일을 GitHub에서 내려받고
--    (bootstrap.sh가 설치할 때 미리 받아 둠), 못 받으면 경고 후 Lua 매처로 동작한다.
--    고른 기록: ~/.local/state/nvim/blink/cmp/frecency.dat
return {
  'saghen/blink.cmp',
  opts = {
    fuzzy = { implementation = 'prefer_rust_with_warning' },
    snippets = {
      active = function(filter)
        local ls = require 'luasnip'
        -- 메뉴 없이 'cp' 같은 트리거 뒤에서 Tab을 누르면 전개 (preset과 같은 동작)
        if not require('blink.cmp').is_visible() and not ls.locally_jumpable(1) and ls.expandable() then return true end
        return ls.locally_jumpable(filter and filter.direction or 1)
      end,
    },
  },
}
