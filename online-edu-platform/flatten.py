def flatten_dict(d, parent_key='', sep='.'):
    items = []
    for k, v in d.items():
        # Construct the new key (e.g., 'parent.child')
        new_key = f"{parent_key}{sep}{k}" if parent_key else k
        
        if isinstance(v, dict):
            # Recursively flatten nested dictionaries
            items.extend(flatten_dict(v, new_key, sep=sep).items())
        else:
            items.append((new_key, v))
            
    return dict(items)

# Example: {"a": {"b": 1}} -> {"a.b": 1}

def top_experts_by_industry(experts, industry, N):
    # Filter by industry
    filtered = [e for e in experts if e["industry"] == industry]

    # Sort by rating (descending)
    sorted_experts = sorted(filtered, key=lambda x: x["rating"], reverse=True)

    # Return top N
    return sorted_experts[:N]


# Example
experts = [
    {"name": "Alice", "industry": "Finance", "years_experience": 10, "rating": 4.8},
    {"name": "Bob", "industry": "Finance", "years_experience": 5,  "rating": 4.2},
    {"name": "Carol", "industry": "Tech",    "years_experience": 7,  "rating": 4.9},
    {"name": "Dan", "industry": "Finance",   "years_experience": 12, "rating": 4.9},
]

print(top_experts_by_industry(experts, "Finance", 2))

def dedupe_experts(experts):
    seen = set()
    unique = []

    for e in experts:
        email = e["email"]
        if email not in seen:
            seen.add(email)
            unique.append(e)

    return unique


# Example
print(dedupe_experts(experts))

''' 
experts = [
    {"name": "Alice", "email": "a@example.com"},
    {"name": "Bob",   "email": "b@example.com"},
    {"name": "Alice2","email": "a@example.com"},  # duplicate
]
'''

requests = [
    {"id": 1, "industry": "Finance"},
    {"id": 2, "industry": "Tech"}
]

availability = [
    {"expert": "Alice", "industry": "Finance"},
    {"expert": "Bob",   "industry": "Tech"},
    {"expert": "Carol", "industry": "Finance"}
]

'''
output
{
    1: ["Alice", "Carol"],
    2: ["Bob"]
}

'''
def match_requests_with_availability(requests, availability):
    result = {}

    for req in requests:
        req_industry = req["industry"]
        req_id = req["id"]

        matches = [
            a["expert"] for a in availability
            if a["industry"] == req_industry
        ]

        result[req_id] = matches

    return result


# Example
print(match_requests_with_availability(requests, availability))

