return {
  {
    "MeanderingProgrammer/render-markdown.nvim",
    dependencies = {
      "nvim-treesitter/nvim-treesitter",
      "nvim-tree/nvim-web-devicons",
    },
    ft = { "markdown" },
    cmd = { "RenderMarkdown" },
    config = function()
      require("render-markdown").setup({})
      vim.keymap.set("n", "<leader>mt", "<cmd>RenderMarkdown toggle<cr>", { desc = "Toggle rendered markdown" })
    end,
  },
  {
    "iamcco/markdown-preview.nvim",
    cmd = { "MarkdownPreviewToggle", "MarkdownPreview", "MarkdownPreviewStop" },
    ft = { "markdown" },
    build = "cd app && ./install.sh",
    init = function()
      vim.g.mkdp_auto_start = 0
      vim.g.mkdp_echo_preview_url = 1
      local function toggle_preview()
        vim.cmd("MarkdownPreviewToggle")
      end
      -- QWERTY p position. On this Dvorak layout that key sends l, which langmap turns into p.
      vim.keymap.set("n", "<leader>mp", toggle_preview, { desc = "Toggle markdown browser preview" })
      -- The Dvorak p letter. langmap turns that typed p into r.
      vim.keymap.set("n", "<leader>mr", toggle_preview, { desc = "Toggle markdown browser preview" })
    end,
  },
}
