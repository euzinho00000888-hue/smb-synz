function love.conf(t)
    t.identity = 'smb_synz_remaster'      -- pasta de save (definida aqui, nao em love.load)
    t.externalstorage = true              -- Android: save em armazenamento externo (mais facil de acessar)
    t.window.title = "Super Mario Bros SYNZ'Z Remaster"
    t.window.width = 800
    t.window.height = 480
    t.window.resizable = true
end
