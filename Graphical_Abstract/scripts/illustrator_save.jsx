#target illustrator
(function () {
    if (app.documents.length === 0 && typeof GA_PDF === "undefined") {
        return;
    }
    var pdfPath = (typeof GA_PDF !== "undefined") ? GA_PDF : "";
    var aiPath = (typeof GA_AI !== "undefined") ? GA_AI : "";
    var pngPath = (typeof GA_PNG !== "undefined") ? GA_PNG : "";
    var tiffPath = (typeof GA_TIFF !== "undefined") ? GA_TIFF : "";
    if (!pdfPath) {
        return;
    }
    var doc = app.open(new File(pdfPath));
    var aiFile = new File(aiPath);
    var opts = new IllustratorSaveOptions();
    opts.pdfCompatible = true;
    opts.embedICCProfile = true;
    doc.saveAs(aiFile, opts);

    if (pngPath) {
        var pngOpts = new ExportOptionsPNG24();
        pngOpts.antiAliasing = true;
        pngOpts.transparency = false;
        pngOpts.horizontalScale = 600 / 72 * 100;
        pngOpts.verticalScale = 600 / 72 * 100;
        doc.exportFile(new File(pngPath), ExportType.PNG24, pngOpts);
    }
    if (tiffPath) {
        var tiffOpts = new ExportOptionsTIFF();
        tiffOpts.resolution = 600;
        tiffOpts.antiAliasing = true;
        tiffOpts.byteOrder = TIFFByteOrder.IBMPC;
        doc.exportFile(new File(tiffPath), ExportType.TIFF, tiffOpts);
    }
    doc.close(SaveOptions.DONOTSAVECHANGES);
})();
