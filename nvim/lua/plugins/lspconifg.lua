return {
  {
    "neovim/nvim-lspconfig",
    dependencies = {
      "hrsh7th/nvim-cmp",
      "hrsh7th/cmp-nvim-lsp",
    },
    event = { 'BufReadPost', 'BufNewFile' },
    config = function()
      -- nvim 0.11: server definitions come from nvim-lspconfig's lsp/*.lua and are
      -- customised with vim.lsp.config(); require('lspconfig') is deprecated.

      -- nvim-cmp capabilities for every server
      vim.lsp.config('*', {
        capabilities = require("cmp_nvim_lsp").default_capabilities(),
      })

      local use_biome = function()
        return vim.fs.root(vim.fn.getcwd(), 'biome.json') ~= nil
      end

      -- Project roots: the nearest tsconfig / package.json / biome.json, not the
      -- monorepo lock file, so each package's own node_modules is used.
      local function nearest(markers)
        return function(bufnr, on_dir)
          local root = vim.fs.root(bufnr, markers)
          if root then
            on_dir(root)
          end
        end
      end

      -- TypeScript / JavaScript
      vim.lsp.config('ts_ls', {
        root_dir = nearest({ 'tsconfig.json', 'jsconfig.json', 'package.json' }),
      })

      -- ESLint: only kept alive when the project also has a biome.json
      vim.lsp.config('eslint', {
        on_attach = function(client)
          if not use_biome() then
            client:stop(true)
          end
        end,
      })

      -- Biome: the project's own binary, npx otherwise
      vim.lsp.config('biome', {
        root_dir = nearest({ 'biome.json', 'biome.jsonc' }),
        cmd = function(dispatchers, config)
          local cmd = { "npx", "biome", "lsp-proxy" }
          local local_bin = config.root_dir and config.root_dir .. '/node_modules/.bin/biome'
          if local_bin and vim.fn.executable(local_bin) == 1 then
            cmd = { local_bin, "lsp-proxy" }
          end
          return vim.lsp.rpc.start(cmd, dispatchers, { cwd = config.root_dir })
        end,
      })

      -- Python: Ruff for lint/format, Pyright for the rest
      vim.lsp.config('pyright', {
        settings = {
          pyright = {
            disableOrganizeImports = true, -- Using Ruff
          },
          python = {
            analysis = {
              ignore = { '*' }, -- Using Ruff
              typeCheckingMode = 'off', -- Using mypy
            }
          }
        }
      })

      -- Lua
      vim.lsp.config('lua_ls', {
        settings = {
          Lua = {
            diagnostics = {
              globals = { "vim" },
            },
          },
        },
      })

      vim.lsp.enable({
        -- TypeScript / JavaScript
        'ts_ls',
        'eslint',
        'biome',
        -- Svelte
        'svelte',
        -- Dart
        'dartls',
        -- Go
        'gopls',
        -- Python
        'ruff',
        'pyright',
        -- Lua
        'lua_ls',
        -- Rust
        'rust_analyzer',
        -- Infra / Config
        'yamlls',
        'dockerls',
        'terraformls',
      })

      vim.keymap.set('n', 'K',  '<cmd>lua vim.lsp.buf.hover()<CR>')
      vim.keymap.set('n', 'gf', '<cmd>lua vim.lsp.buf.format()<CR>')
      vim.keymap.set('n', 'gr', '<cmd>lua vim.lsp.buf.references()<CR>')
      vim.keymap.set('n', 'gd', '<cmd>lua vim.lsp.buf.definition()<CR>')
      vim.keymap.set('n', 'gD', '<cmd>lua vim.lsp.buf.declaration()<CR>')
      vim.keymap.set('n', 'gi', '<cmd>lua vim.lsp.buf.implementation()<CR>')
      vim.keymap.set('n', 'gn', '<cmd>lua vim.lsp.buf.rename()<CR>')
      vim.keymap.set('n', 'ga', '<cmd>lua vim.lsp.buf.code_action()<CR>')
      vim.keymap.set('n', 'ge', '<cmd>lua vim.diagnostic.open_float()<CR>')
      vim.keymap.set('n', 'g]', '<cmd>lua vim.diagnostic.jump({ count = 1, float = true })<CR>')
      vim.keymap.set('n', 'g[', '<cmd>lua vim.diagnostic.jump({ count = -1, float = true })<CR>')
      vim.keymap.set("n", "<space>e", "<cmd>lua vim.diagnostic.open_float()<CR>")
    end
  }
}
