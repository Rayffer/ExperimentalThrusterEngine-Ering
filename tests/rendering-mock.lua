local M={all={},created=0,surfaces={},forces={}}
function M.install(players)
  game.surfaces=M.surfaces;game.forces=M.forces
  game.create_surface=function(name,settings)
    assert(not M.surfaces[name] and settings.width==64 and settings.height==64)
    M.created=M.created+1
    local s={name=name,index=M.created,valid=true,generated=false}
    s.is_chunk_generated=function(p) assert(p[1]==0 and p[2]==0);return s.generated end
    s.request_to_generate_chunks=function(p,r) assert(p.x==16 and p.y==16 and r==0 and s.generate_with_lab_tiles) end
    s.force_generate_chunk_requests=function() s.generated=true end
    M.surfaces[name]=s;M.surfaces[s.index]=s;return s
  end
  rendering={}
  local keys={draw_line={from=true,to=true,width=true,dash_length=true,gap_length=true},draw_circle={target=true,radius=true,filled=true},draw_rectangle={left_top=true,right_bottom=true,filled=true,draw_on_ground=true},draw_text={target=true,text=true,alignment=true,vertical_alignment=true,scale=true,scale_with_zoom=true}}
  for kind,allowed in pairs(keys) do
    rendering[kind]=function(args)
      assert(args.surface.valid and args.surface.generated and args.render_mode=='game' and #args.players==1 and players[args.players[1]])
      assert(type(args.color)=='table')
      for k in pairs(args) do assert(allowed[k] or k=='surface' or k=='players' or k=='render_mode' or k=='color',kind..':'..k) end
      if kind=='draw_line' then assert(args.width>0 and args.from.x and args.to.x) end
      if kind=='draw_circle' then assert(args.radius>0 and args.filled) end
      if kind=='draw_text' then assert(args.vertical_alignment=='middle' and (args.alignment=='right' or args.alignment=='center')) end
      local o={valid=true,args=args,kind=kind};o.destroy=function() assert(o.valid);o.valid=false end
      M.all[#M.all+1]=o;return o
    end
  end
  M.enable_bitmap=function()
    rendering.draw_bitmap=function(args)
      assert(args.surface.valid and args.surface.generated and args.render_mode=='game' and #args.players==1 and players[args.players[1]])
      assert(args.bitmap_format=='rgba8888' and args.bitmap_width==712 and args.bitmap_height==256)
      assert(#args.pixels==args.bitmap_width*args.bitmap_height*4)
      assert(args.sprite_width==712/32 and args.sprite_height==8 and args.render_layer=='object')
      assert(args.target.x==16 and args.target.y==16)
      local o={valid=true,args=args,kind='draw_bitmap'};o.destroy=function() assert(o.valid);o.valid=false end
      M.all[#M.all+1]=o;return o
    end
  end
end
return M
