enum LightPageScript {
    static let source = #"""
    (() => {
      if (!document.documentElement || document.getElementById('mcu-helper-light-page')) return;
      const style = document.createElement('style');
      style.id = 'mcu-helper-light-page';
      style.textContent = `
        :root,html,body { color-scheme:light!important; }
        input,select,textarea,button { color-scheme:light; }
      `;
      document.documentElement.appendChild(style);
    })();
    """#
}
