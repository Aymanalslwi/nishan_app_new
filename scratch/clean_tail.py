with open('scratch/line_37_content.txt', 'r', encoding='utf-8') as f:
    lines = f.readlines()

# Clean prefix like "3937: "
cleaned = []
for line in lines:
    if ': ' in line[:10] and line[:4].strip().isdigit():
        cleaned.append(line.split(': ', 1)[1])
    else:
        cleaned.append(line)

with open('scratch/cleaned_tail.js', 'w', encoding='utf-8') as f:
    f.writelines(cleaned)

print("Saved cleaned tail. Total lines:", len(cleaned))
