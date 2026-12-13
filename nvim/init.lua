-- ~/.config/nvim/init.lua — VSCode-подобные бинды для morowctl edit
-- Лёгкий конфиг: без внешних плагинов, только встроенные возможности Neovim.

vim.g.mapleader = " "
vim.opt.number = true
vim.opt.relativenumber = true
vim.opt.expandtab = true
vim.opt.shiftwidth = 2
vim.opt.tabstop = 2
vim.opt.smartindent = true
vim.opt.termguicolors = true
vim.opt.clipboard = "unnamedplus"
vim.opt.ignorecase = true
vim.opt.smartcase = true
vim.opt.wrap = false

local map = vim.keymap.set

-- === VSCode-подобные бинды ===
-- Сохранение / выход
map("n", "<C-s>", "<cmd>w<cr>", { desc = "Save" })
map("i", "<C-s>", "<esc><cmd>w<cr>a", { desc = "Save" })
map("n", "<C-q>", "<cmd>q<cr>", { desc = "Quit" })

-- Навигация / поиск (как в VSCode)
map("n", "<C-p>", "<cmd>Telescope find_files<cr>", { desc = "Quick open" })
map("n", "<C-f>", "/", { desc = "Find" })
map("n", "<C-h>", "<C-w>h")
map("n", "<C-l>", "<C-w>l")
map("n", "<C-j>", "<C-w>j")
map("n", "<C-k>", "<C-w>k")

-- Комментирование (как Ctrl+/ в VSCode)
map("n", "<C-/>", "gcc", { remap = true, desc = "Toggle comment" })
map("v", "<C-/>", "gc", { remap = true, desc = "Toggle comment" })

-- Дублирование строки (Shift+Alt+Down/Up)
map("n", "<A-Down>", "<cmd>t.<cr>")
map("n", "<A-Up>", "<cmd>t.-2<cr>")

-- Перемещение строк (Alt+Up/Down)
map("n", "<A-j>", "<cmd>m .+1<cr>==")
map("n", "<A-k>", "<cmd>m .-2<cr>==")

-- Форматирование
map("n", "<leader>f", function()
  vim.lsp.buf.format({ async = true })
end, { desc = "Format" })

-- Панель файлов (Netrw встроен)
map("n", "<leader>e", "<cmd>Ex<cr>", { desc = "Explorer" })

-- Быстрое сохранение и выход
map("n", "<leader>w", "<cmd>w<cr>")
map("n", "<leader>q", "<cmd>q<cr>")

-- Отмена/повтор
map("n", "<C-z>", "u")
map("n", "<C-y>", "<C-r>")

print("morowctl neovim (VSCode binds) ready")
