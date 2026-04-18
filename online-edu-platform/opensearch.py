from opensearchpy import OpenSearch

client = OpenSearch(
    hosts=[{"host": "localhost", "port": 9200}],
    use_ssl=False,
    verify_certs=False
)

print(client.info())

index_name = "my_index"

settings = {
    "settings": {
        "number_of_shards": 1,
        "number_of_replicas": 0
    },
    "mappings": {
        "properties": {
            "title": {"type": "text"},
            "content": {"type": "text"},
            "timestamp": {"type": "date"}
        }
    }
}

client.indices.create(index=index_name, body=settings, ignore=400)

doc = {
    "title": "Hello OpenSearch",
    "content": "This is my first document",
    "timestamp": "2026-03-28T22:00:00"
}

response = client.index(index="my_index", body=doc)
print(response)

query = {
    "query": {
        "match": {
            "content": "first"
        }
    }
}

results = client.search(index="my_index", body=query)
print(results)

