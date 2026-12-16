-- Markdown 렌더링 (nvim 안에서 보기)
--  - .md를 열면 제목/표/코드 블록/체크박스/인용문/콜아웃을 꾸며서 표시
--  - 커서가 있는 줄과 insert 모드에서는 원래 문법이 보여서 그대로 편집 가능
--  - 수식($...$, $$...$$)은 커서가 없는 줄에서 유니코드로 바꿔 표시 (\alpha^2 → α^2, \frac{a}{b} → a/b)
--    변환기 latex2text(pylatexenc)가 필요하다. 없으면 수식은 문법 색만 입힌 원문으로 보인다
--  - <leader>tm 으로 켜고 끄기
--  - Nerd Font가 없으면(init.lua의 vim.g.have_nerd_font) 아이콘을 일반 문자로 대체
return {
  'MeanderingProgrammer/render-markdown.nvim',
  ft = { 'markdown' },
  dependencies = { 'nvim-treesitter/nvim-treesitter' },
  keys = {
    { '<leader>tm', '<cmd>RenderMarkdown buf_toggle<cr>', ft = 'markdown', desc = '[T]oggle [M]arkdown render' },
  },
  config = function()
    -- yaml: 문서 맨 위 front matter(--- ... ---) / latex: 수식 찾기와 문법 색
    require('nvim-treesitter').install { 'yaml', 'latex' }

    ---@module 'render-markdown'
    ---@type render.md.UserConfig
    local opts = {
      -- 수식 변환기: scripts/bootstrap.sh가 uv tool로 설치 (utftex는 따로 설치한 경우에만 쓰임)
      --  replace: 여러 줄 $$ 블록도 원문을 숨기고 그 자리에 표시 (기본값 center는 블록 위에 한 줄 더 그리고 원문을 그대로 둔다)
      latex = { converter = { 'utftex', 'latex2text' }, position = 'replace' },
    }

    if not vim.g.have_nerd_font then
      -- 콜아웃(> [!NOTE] 등): 앞의 아이콘을 떼고 글자만
      local callouts = {}
      for name, callout in pairs(require('render-markdown.settings').callout.default) do
        callouts[name] = { rendered = callout.rendered:gsub('^%S+ ', '') }
      end

      opts = vim.tbl_deep_extend('force', opts, {
        heading = { icons = { '# ', '## ', '### ', '#### ', '##### ', '###### ' } },
        checkbox = { unchecked = { icon = '☐ ' }, checked = { icon = '☑ ' } },
        callout = callouts,
        code = { language_icon = false },
        link = { enabled = false }, -- 링크 앞 아이콘
        sign = { enabled = false }, -- 왼쪽 sign column 아이콘
      })
    end

    require('render-markdown').setup(opts)
  end,
}
