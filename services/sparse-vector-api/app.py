##numpy
##Flask
##scikit-learn
import pickle
from flask import Flask, request, jsonify
from sklearn.feature_extraction.text import TfidfVectorizer
import numpy as np
import os
import re

# --- Configuración Inicial ---
app = Flask(__name__)

VECTORIZER_PATH = 'tfidf_vectorizer.pkl'
vectorizer = None

# --- Función de limpieza de texto ---
def clean_text(text):
    """Normaliza espacios y elimina caracteres de control."""
    text = re.sub(r'\s+', ' ', text)  # colapsa saltos de línea, tabs, etc.
    return text.strip()

# --- Función para Cargar o Entrenar el Modelo TF-IDF ---
def initialize_vectorizer():
    global vectorizer
    print("Inicializando el vectorizador TF-IDF...")

    if os.path.exists(VECTORIZER_PATH):
        print(f"Cargando vectorizador existente desde {VECTORIZER_PATH}...")
        with open(VECTORIZER_PATH, 'rb') as f:
            vectorizer = pickle.load(f)
        print("Vectorizador cargado exitosamente.")
        return

    try:
        with open('corpus.txt', 'r', encoding='utf-8') as f:
            corpus_text = f.read()

        # --- CORRECCIÓN PRINCIPAL ---
        # 1. Dividir en párrafos (doble salto de línea) en lugar de línea a línea
        raw_chunks = re.split(r'\n{2,}', corpus_text)

        # 2. Limpiar y filtrar chunks vacíos o demasiado cortos
        documents = [
            clean_text(chunk)
            for chunk in raw_chunks
            if len(clean_text(chunk)) > 30  # descarta líneas vacías y muy cortas
        ]

        print(f"Entrenando vectorizador con {len(documents)} documentos limpios...")
        print(f"Ejemplo de documento: {documents[0][:100]!r}")

        vectorizer = TfidfVectorizer(
            max_features=20000,
            stop_words=None,
            # analyzer='word' ya es el default, pero lo dejamos explícito
            analyzer='word',
            # strip_accents normaliza acentos para mejor matching
            strip_accents='unicode',
            # min_df=2 elimina términos que aparecen en un solo párrafo
            min_df=2,
        )
        vectorizer.fit(documents)

        with open(VECTORIZER_PATH, 'wb') as f:
            pickle.dump(vectorizer, f)
        print(f"Vectorizador guardado en {VECTORIZER_PATH}. Vocab size: {len(vectorizer.vocabulary_)}")

    except FileNotFoundError:
        print("ERROR: 'corpus.txt' no encontrado. Ejecuta pdf_to_corpus.py primero.")
        vectorizer = None


# --- Endpoint ---
@app.route('/sparse-vector', methods=['POST'])
def get_sparse_vector():
    data = request.get_json()
    print("REQUEST JSON keys:", list(data.keys()) if isinstance(data, dict) else type(data))
    print("text length:", len(data.get('text','')) if isinstance(data, dict) else 'no-json')
    print("text preview:", (data.get('text','')[:200] if isinstance(data, dict) else 'no-json'))

    if not data or 'text' not in data:
        return jsonify({"error":"La petición debe ser JSON con clave 'text' y valor no vacío."}), 400
    if not data['text'].strip():
        return jsonify({"error":"El campo 'text' está vacío."}), 400
    if vectorizer is None:
        return jsonify({"error": "Vectorizador no inicializado. Revisa el log del servidor."}), 500

    data = request.get_json()
    if not data or 'text' not in data:
        return jsonify({"error": "La petición debe tener la clave 'text'."}), 400

    # Limpiar el texto entrante de la misma forma que el corpus
    text_to_transform = clean_text(data['text'])

    vector = vectorizer.transform([text_to_transform])
    coo_matrix = vector.tocoo()

    indices = [int(i) for i in coo_matrix.col]
    values = [float(v) for v in coo_matrix.data]

    return jsonify({"indices": indices, "values": values})


# --- Arranque ---
if __name__ == '__main__':
    initialize_vectorizer()
    app.run(host='0.0.0.0', port=5000, debug=True)