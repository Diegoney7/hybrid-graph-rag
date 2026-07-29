## PyMuPDF
# pdf_to_corpus.py
import fitz  # PyMuPDF
import sys
import re

def clean_text(text):
    """Normaliza espacios múltiples y caracteres de control raros."""
    # Conserva los saltos de párrafo reales (doble \n) pero elimina los simples dentro de un párrafo
    # PyMuPDF a veces parte líneas con \n aunque sean el mismo párrafo
    text = re.sub(r'(?<!\n)\n(?!\n)', ' ', text)   # \n simple → espacio
    text = re.sub(r' {2,}', ' ', text)              # espacios múltiples → uno
    text = re.sub(r'\n{3,}', '\n\n', text)          # más de 2 saltos → 2
    return text.strip()

def extract_text_from_pdf(pdf_path, corpus_path):
    """
    Lee un PDF, extrae el texto página a página, lo limpia
    y lo guarda en corpus.txt con párrafos separados por línea en blanco.
    """
    print(f"Abriendo PDF: {pdf_path}")
    try:
        doc = fitz.open(pdf_path)
    except Exception as e:
        print(f"Error al abrir el PDF: {e}")
        return

    print(f"Páginas: {doc.page_count}. Extrayendo...")

    all_pages_text = []
    for page_num in range(doc.page_count):
        page = doc.load_page(page_num)
        page_text = page.get_text()
        page_text = clean_text(page_text)
        if page_text:  # omitir páginas vacías (imágenes, portadas)
            all_pages_text.append(page_text)

    doc.close()

    # Unir páginas con doble salto para que el vectorizador las separe bien
    full_text = '\n\n'.join(all_pages_text)

    try:
        with open(corpus_path, "w", encoding="utf-8") as f:
            f.write(full_text)
        print(f"Éxito. Corpus guardado en: {corpus_path}")
        print(f"Total de caracteres: {len(full_text)}")
        # Vista previa de los primeros 200 caracteres
        print(f"Vista previa:\n{full_text[:200]}")
    except Exception as e:
        print(f"Error al guardar {corpus_path}: {e}")


if __name__ == "__main__":
    if len(sys.argv) < 2:
        print('Uso: python pdf_to_corpus.py "ruta/al/libro.pdf"')
        print('Ejemplo: python pdf_to_corpus.py "El Arte de la Guerra.pdf"')
    else:
        pdf_file_path = sys.argv[1]
        corpus_file_path = "corpus.txt"
        extract_text_from_pdf(pdf_file_path, corpus_file_path)
