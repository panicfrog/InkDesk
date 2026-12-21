(() => {
  const emit = m => window.webkit.messageHandlers.ink.postMessage(m)
  let rendition, latest
  window.setPoints = size => rendition.themes.fontSize(size + "px")
  window.startBook = async (payload, spot, spine, points) => {
    try {
      const book = ePub(payload, {encoding:"base64", openAs:"base64", replacements:"blobUrl"})
      await book.ready
      rendition = book.renderTo("pages", {
        width:"100%", height:"100%", flow:"paginated", spread:"none",
        allowScriptedContent:false, allowPopups:false
      })
      rendition.on("relocated", loc => {
        if (!loc || !loc.start) return
        latest = loc.start.cfi
        emit({type:"location", index:loc.start.index, cfi:latest})
      })
      rendition.on("displayError", () => emit({type:"error"}))
      rendition.themes.default({body:{"line-height":"1.8 !important","overflow-wrap":"anywhere"}})
      window.setPoints(points)
      await rendition.display(spot || spine)
      return true
    } catch(e) {emit({type:"error"}); return false}
  }
  window.moveBook = async op => {
    try {
      if(op==="next") await rendition.next()
      else if(op==="prev") await rendition.prev()
      else if(/^\d+$/.test(op)) await rendition.display(Number(op))
    } catch {emit({type:"error"})}
    return true
  }
  emit({type:"boot"})
})()
