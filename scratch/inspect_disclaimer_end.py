with open('backend/dashboard/templates/dashboard/free_fire_check.html', 'r', encoding='utf-8') as f:
    text = f.read()

pos_disc = text.rfind('legal-disclaimer-box')
end_disc = text.find('</div>', pos_disc) + 6
print("End of disclaimer div snippet:")
print(text[end_disc:end_disc+400])
