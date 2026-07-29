# Hybrid Graph-RAG & Agentic Orchestration Architecture

[![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)](LICENSE)
[![Docker](https://img.shields.io/badge/Docker-Enabled-blue.svg)](https://www.docker.com/)
[![Python](https://img.shields.io/badge/Python-3.10%2B-green.svg)](https://www.python.org/)
[![LightRAG](https://img.shields.io/badge/Graph--RAG-LightRAG-orange.svg)](https://github.com/HKUDS/LightRAG)

An enterprise-grade, privacy-preserving **Agentic Artificial Intelligence & Advanced Retrieval-Augmented Generation (RAG)** platform designed for complex normative, legal, and institutional document QA.

This project combines **Knowledge Graph Extraction (Graph-RAG)**, **Dense & Sparse Hybrid Vector Retrieval (TF-IDF + Qdrant)**, and **Multi-Agent Workflow Automation (n8n)** using locally hosted Large Language Models (LLMs) via **Ollama**.

---

## 🏛️ System Architecture

The architecture decouples knowledge extraction, vector retrieval, and workflow orchestration into modular microservices:

```mermaid
flowchart TB
    subgraph DataIngestion ["1. Data Ingestion & Corpus Extraction"]
        PDF["PDF / Normative Docs"] --> PyMuPDF["PyMuPDF Processing (CreateCorpus.py)"]
        PyMuPDF --> Corpus["corpus.txt"]
    end

    subgraph SparseAPI ["2. Sparse Vector Service"]
        Corpus --> FlaskAPI["Flask Microservice (app.py)"]
        FlaskAPI --> TFIDF["TF-IDF Vectorizer (scikit-learn)"]
        TFIDF --> SparseEndpoint["POST /sparse-vector"]
    end

    subgraph GraphRAG ["3. Graph-RAG & Dense Retrieval Engine"]
        Corpus --> LightRAG["LightRAG Engine"]
        LightRAG -- "Entity & Relationship Graph" --> Memgraph["Memgraph Knowledge Graph"]
        LightRAG -- "Graph Visualizer" --> MemgraphLab["Memgraph Lab UI"]
        Corpus -- "Dense Embeddings" --> Qdrant["Qdrant Vector DB"]
    end

    subgraph AgenticOrchestrator ["4. Agentic Workflow & LLM Inference"]
        UserQuestion["User Query"] --> N8N["n8n Agentic Orchestrator"]
        N8N -- "Hybrid Query (Dense + Sparse + Graph)" --> LightRAG
        N8N -- "Sparse Representation Request" --> SparseEndpoint
        N8N -- "Prompting & Reasoning" --> Ollama["Ollama Local LLM (Gemma 3 / Llama 3)"]
        Ollama --> GeneratedResponse["Contextual Answer"]
    end
```

---

## ✨ Key Technical Highlights

1. **Graph-RAG (Knowledge Graph RAG)**:
   - Powered by **LightRAG** and backed by **Memgraph**.
   - Extracts structured domain entities (*e.g., DocumentoNormativo, UnidadOrganica, ServicioMigratorio, RolActor*) and models non-linear relationships across documents.

2. **Hybrid Search (Sparse + Dense Retrieval)**:
   - **Dense Retrieval**: High-dimensional semantic embeddings stored in **Qdrant** using `nomic-embed-text`.
   - **Sparse Retrieval**: Custom **TF-IDF Flask REST API** delivering lexical frequency matching for domain-specific terminology.

3. **Multi-Agent Orchestration**:
   - **n8n** manages automated pipelines, error fallback, prompt engineering, and external tool integration.

4. **100% Data Sovereignty & Local LLM Execution**:
   - Powered by **Ollama** (`gemma3:4b`, `llama3.2`), optimized for hardware acceleration (Apple Silicon Metal / NVIDIA CUDA). No third-party API dependencies required.

---

## 📂 Repository Structure

```text
Proyecto_IA_Agentica/
├── LICENSE
├── README.md
├── .gitignore
└── services/
    ├── graph-rag-n8n/          # n8n Orchestrator, LightRAG, Memgraph & Qdrant Stack
    │   ├── docker-compose.yml
    │   └── .env.example
    ├── sparse-vector-api/      # Flask API for TF-IDF Sparse Vector Generation
    │   ├── app.py
    │   ├── CreateCorpus.py
    │   └── requirements.txt
    └── llm-inference/          # Local LLM Server & Model Downloader
        ├── docker-compose.yml
        ├── Dockerfile.sglang
        ├── download_model.py
        └── .env.example
```

---

## 🚀 Quickstart & Deployment

### Prerequisites
- [Docker](https://www.docker.com/) & Docker Compose
- [Python 3.10+](https://www.python.org/)
- [Ollama](https://ollama.com/) (installed locally or via container)

### Step 1: Clone the Repository
```bash
git clone https://github.com/your-username/Proyecto_IA_Agentica.git
cd Proyecto_IA_Agentica
```

### Step 2: Launch the Microservices
Navigate to `services/graph-rag-n8n/`, set up environment variables, and launch the stack:

```bash
cd services/graph-rag-n8n
cp .env.example .env
docker compose up -d
```

### Step 3: Run the Sparse Vector API
Navigate to `services/sparse-vector-api/`, install dependencies, and launch the Flask server:

```bash
cd ../sparse-vector-api
pip install -r requirements.txt
python app.py
```

The API will run on `http://localhost:5000/sparse-vector`.

---

## 📊 Evaluation & Use Cases

- **Regulatory & Legal Document QA**: Resolving complex institutional queries across hierarchical regulations.
- **Enterprise Knowledge Management**: Navigating interconnected organizational entities and procedural manuals.
- **Academic Research in RAG Architectures**: Benchmarking Graph-RAG vs. traditional Dense Vector Search.

---

## 📜 License
Distributed under the [MIT License](LICENSE).
