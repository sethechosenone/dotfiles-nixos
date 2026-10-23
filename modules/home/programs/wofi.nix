{ config, ... }: let
  radius = "8px";
in {
  programs.wofi = {
    enable = true;
    settings = {
      location = "top";
      allow_markup = true;
      allow_images = true;
      width = 750;
      yoffset = 5;
      key_expand = "Tab";
    };
    style = ''
      #window {
        background-color: transparent;
      }
      #outer-box {
        background-color: #${config.lib.stylix.colors.base00};
        border-radius: ${radius};
        transition: none;
        padding-bottom: ${radius};
      }
      #scroll { border-radius: ${radius}; }
      #input {
        border-radius: ${radius};
        border-width: 0;
        margin: 10px 5px;
      }
      #entry:selected { padding: 0.5em; }
      #entry:unselected { padding: 0.5em; }
      /* GTK3 draws a dotted focus outline on the selected row */
      #entry { outline: none; }
      #entry > image { padding: 2px; }
      expander > list { border-radius: ${radius}; }
    '';
  };
}
