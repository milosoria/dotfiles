-- ctrl+h/j/k/l entre splits de nvim y panes de tmux. En Rex (sin tmux) el plugin no sirve,
-- porque solo sabe hablar con tmux: ahí lo reemplaza un atajo en config/keymaps.lua.
local in_rex = vim.env.TERM_PROGRAM == "rex" and vim.env.TMUX == nil

return {
  "christoomey/vim-tmux-navigator",
  cond = not in_rex,
  cmd = {
    "TmuxNavigateLeft",
    "TmuxNavigateDown",
    "TmuxNavigateUp",
    "TmuxNavigateRight",
    "TmuxNavigatePrevious",
  },
  keys = {
    { "<c-h>", "<cmd><C-U>TmuxNavigateLeft<cr>" },
    { "<c-j>", "<cmd><C-U>TmuxNavigateDown<cr>" },
    { "<c-k>", "<cmd><C-U>TmuxNavigateUp<cr>" },
    { "<c-l>", "<cmd><C-U>TmuxNavigateRight<cr>" },
    { "<c-\\>", "<cmd><C-U>TmuxNavigatePrevious<cr>" },
  },
}
