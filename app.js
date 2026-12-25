(() => {
  const dialog = document.getElementById("lightbox");
  const dialogImg = document.getElementById("lightbox-img");
  const dialogCaption = document.getElementById("lightbox-caption");
  const closeBtn = dialog ? dialog.querySelector(".lightbox-close") : null;

  function openShot(btn) {
    if (!dialog || typeof dialog.showModal !== "function") return;
    const img = btn.querySelector("img");
    if (!img) return;
    const figure = btn.closest("figure");
    let caption = "";
    if (figure) {
      const h3 = figure.querySelector("figcaption h3");
      const p = figure.querySelector("figcaption p");
      caption = [h3 ? h3.textContent.trim() : "", p ? p.textContent.trim() : ""]
        .filter(Boolean)
        .join(". ");
    }
    dialogImg.src = img.currentSrc || img.src;
    dialogImg.alt = img.alt;
    dialogCaption.textContent = caption;
    dialog.showModal();
    if (closeBtn) closeBtn.focus();
  }

  document.querySelectorAll("[data-shot]").forEach((el) => {
    el.addEventListener("click", (event) => {
      if (el.tagName === "A") event.preventDefault();
      openShot(el);
    });
  });

  if (dialog) {
    if (closeBtn) closeBtn.addEventListener("click", () => dialog.close());
    dialog.addEventListener("click", (event) => {
      if (event.target === dialog) dialog.close();
    });
    dialog.addEventListener("close", () => {
      dialogImg.src = "";
      dialogImg.alt = "";
      dialogCaption.textContent = "";
    });
  }

  async function copyText(text) {
    if (navigator.clipboard && window.isSecureContext) {
      await navigator.clipboard.writeText(text);
      return;
    }
    const area = document.createElement("textarea");
    area.value = text;
    area.setAttribute("readonly", "");
    area.style.position = "fixed";
    area.style.opacity = "0";
    document.body.appendChild(area);
    area.select();
    const ok = document.execCommand("copy");
    document.body.removeChild(area);
    if (!ok) throw new Error("copy failed");
  }

  document.querySelectorAll(".code").forEach((block) => {
    const btn = block.querySelector(".copy");
    const status = block.querySelector(".copy-status");
    const codeEl = block.querySelector("pre code");
    if (!btn || !codeEl) return;
    let timer;
    btn.addEventListener("click", async () => {
      try {
        await copyText(codeEl.textContent.trim());
        btn.textContent = "Copied";
        btn.dataset.done = "true";
        if (status) status.textContent = "Command copied to the clipboard.";
        clearTimeout(timer);
        timer = setTimeout(() => {
          btn.textContent = "Copy";
          delete btn.dataset.done;
          if (status) status.textContent = "";
        }, 2200);
      } catch (error) {
        btn.textContent = "Select and copy";
        try {
          const range = document.createRange();
          range.selectNodeContents(codeEl);
          const selection = window.getSelection();
          selection.removeAllRanges();
          selection.addRange(range);
        } catch (selectError) { /* selection is a fallback, not required */ }
        if (status) status.textContent = "Copy did not work. The command is selected; press Ctrl+C or Cmd+C.";
        clearTimeout(timer);
        timer = setTimeout(() => {
          btn.textContent = "Copy";
          if (status) status.textContent = "";
        }, 5000);
      }
    });
  });
})();
