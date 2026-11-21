return {
  {
    -- maintained fork of norcalli/nvim-colorizer.lua (same module name);
    -- the original still calls vim.tbl_flatten, removed in nvim 0.13
    "catgoose/nvim-colorizer.lua",
    event = "BufReadPre",
    opts = {
      user_default_options = {
        mode = "background",
        names = false,
      },
    },
  }
}
