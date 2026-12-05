# 既定のエンジンは LuaLaTeX (日本語は luatexja)。latexmk だけで PDF まで作る。
$pdf_mode = 4;
$lualatex = 'lualatex -interaction=nonstopmode -halt-on-error -file-line-error %O %S';
