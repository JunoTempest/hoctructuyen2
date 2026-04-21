// web/pdf_worker_fix.js
// Thay thế / merge vào file pdf_worker.js hiện tại trong thư mục web/
// Yêu cầu: pdf.js đã được load trước (pdfjsLib available globally)
//
// Fix chính: pdfRenderPage tính scale theo container width để PDF fill đủ màn hình,
// thay vì dùng scale cố định (thường là 1.5) khiến PDF nhỏ tý.

const _pdfDocs = {};

/**
 * Load PDF từ URL, trả về số trang.
 * @param {string} docId  - ID duy nhất để lưu vào cache
 * @param {string} url    - URL tải PDF (Firebase Storage download URL)
 * @returns {Promise<number>} - Tổng số trang
 */
window.pdfLoad = async function(docId, url) {
  try {
    if (_pdfDocs[docId]) {
      _pdfDocs[docId].destroy();
      delete _pdfDocs[docId];
    }
    const loadingTask = pdfjsLib.getDocument({
      url,
      cMapUrl: 'https://cdnjs.cloudflare.com/ajax/libs/pdf.js/3.11.174/cmaps/',
      cMapPacked: true,
    });
    const doc = await loadingTask.promise;
    _pdfDocs[docId] = doc;
    return doc.numPages;
  } catch (e) {
    console.error('[pdfLoad] error:', e);
    return 0;
  }
};

/**
 * Render 1 trang PDF vào canvas, scale theo chiều rộng container.
 *
 * FIX SO VỚI BẢN CŨ:
 *   - Lấy containerWidth từ parentElement của canvas (chứ không hardcode scale 1.5)
 *   - canvas.width/height được set theo viewport đã scale → PDF fill đúng
 *   - canvas style width/height = 100% (set từ Dart) nên object-fit:contain scale tiếp để giữ tỉ lệ
 *
 * @param {string} docId    - ID đã load bằng pdfLoad
 * @param {number} pageNum  - Số trang (1-indexed)
 * @param {string} canvasId - id của <canvas> element
 * @returns {Promise<boolean>}
 */
window.pdfRenderPage = async function(docId, pageNum, canvasId) {
  try {
    const doc = _pdfDocs[docId];
    if (!doc) return false;

    const page = await doc.getPage(pageNum);
    const canvas = document.getElementById(canvasId);
    if (!canvas) return false;

    const container = canvas.parentElement;

    // Lấy kích thước container thực tế (sau khi CSS đã render)
    const containerW = container ? container.clientWidth  : 0;
    const containerH = container ? container.clientHeight : 0;

    // Viewport gốc ở scale=1
    const baseViewport = page.getViewport({ scale: 1 });

    let scale;
    if (containerW > 0 && containerH > 0) {
      // Scale theo chiều nào nhỏ hơn để fit cả 2 chiều (giống object-fit: contain)
      const scaleW = containerW  / baseViewport.width;
      const scaleH = containerH / baseViewport.height;
      scale = Math.min(scaleW, scaleH);
    } else if (containerW > 0) {
      scale = containerW / baseViewport.width;
    } else {
      // Fallback nếu container chưa có kích thước
      scale = window.devicePixelRatio || 1.5;
    }

    // Nhân thêm devicePixelRatio để canvas sắc nét trên màn HiDPI / Retina
    const dpr = window.devicePixelRatio || 1;
    const viewport = page.getViewport({ scale: scale * dpr });

    canvas.width  = viewport.width;
    canvas.height = viewport.height;

    // CSS size = kích thước logic (không nhân dpr) → browser tự scale lên
    canvas.style.width  = (viewport.width  / dpr) + 'px';
    canvas.style.height = (viewport.height / dpr) + 'px';

    const ctx = canvas.getContext('2d');
    ctx.clearRect(0, 0, canvas.width, canvas.height);

    await page.render({
      canvasContext: ctx,
      viewport,
    }).promise;

    return true;
  } catch (e) {
    console.error('[pdfRenderPage] error:', e);
    return false;
  }
};

/**
 * Giải phóng bộ nhớ sau khi không dùng nữa.
 */
window.pdfUnload = function(docId) {
  if (_pdfDocs[docId]) {
    _pdfDocs[docId].destroy();
    delete _pdfDocs[docId];
  }
};
